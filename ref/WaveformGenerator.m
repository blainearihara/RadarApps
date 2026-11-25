classdef WaveformGenerator < handle
    % WaveformGenerator - Generates baseband radar waveforms for pulse compression
    %
    % Supported waveform types:
    %   'LFM'      - Linear Frequency Modulated chirp
    %   'NLFM'     - Non-Linear FM using power-law frequency trajectory
    %   'TANNLFM'  - Non-Linear FM using tangent/linear hybrid trajectory
    %
    % All waveforms are generated in BASEBAND, meaning the instantaneous
    % frequency sweeps from -BW/2 to +BW/2 (centered at 0 Hz). The center
    % (carrier) frequency is NOT embedded in the waveform phase. This is
    % critical because the radar signal processing chain (matched filtering,
    % Doppler processing, beamforming) operates on baseband IQ data where
    % the carrier has already been mixed out.
    %
    % Usage:
    %   wf_struct.pulse_width_s   = 162e-6;
    %   wf_struct.bw_hz           = 1.4e6;
    %   wf_struct.sample_freq_hz  = 2.8e6;
    %   wf_struct.prf_hz          = 900;
    %   wf_struct.waveform_type   = 'TANNLFM';
    %   wf_struct.a_tanfm         = 0.5;
    %   wf_struct.g_tanfm         = 1.5;
    %   gen = WaveformGenerator(wf_struct);
    %
    % Key outputs:
    %   gen.Waveform       - Complex baseband waveform samples (column vector)
    %   gen.MatchedFilter  - Frequency-domain matched filter for pulse compression
    %   gen.FreqVector     - Baseband instantaneous frequency (Hz), centered at 0
    %   gen.ACF            - Normalized autocorrelation function
    
    % =====================================================================
    % Properties
    % =====================================================================
    properties
        % --- Waveform definition parameters ---
        WaveformType          % Waveform type: 'LFM', 'NLFM', or 'TANNLFM'
        PulseWidth_s          % Pulse width in seconds
        Bandwidth_Hz          % Chirp bandwidth in Hz
        SampleRate_Hz         % ADC sampling rate in Hz
        WindowType            % Amplitude window type: 'none','hamming','hann','blackman','kaiser','tukey','taylor','chebyshev'
        
        % --- NLFM-specific parameters (power-law variant) ---
        NLFMParameter         % Controls non-linearity: 0 = linear, 1 = strongly curved (maps to exponent alpha in [1, 3])
        
        % --- TANNLFM-specific parameters (tangent/linear hybrid) ---
        TanNLFMParams         % Struct with fields:
                              %   .a_tanfm    - Mixing ratio: 0 = pure LFM, 1 = pure tangent FM
                              %   .g_tanfm    - Controls steepness of tangent curve (higher = more curvature)
                              %   .up_or_down - Chirp direction: 0 = upward, 1 = downward
        
        % --- System parameters (used for PRI context and matched filter sizing) ---
        CenterFrequency_Hz    % Carrier frequency in Hz (stored for reference, NOT used in phase computation)
        PRF_Hz                % Pulse repetition frequency in Hz
        PRI_s                 % Pulse repetition interval in seconds
        PulseDuty             % Duty cycle (pulse_width * PRF)
        RxDuration_s          % Receive window duration in seconds
        Lambda_m              % Wavelength in meters (c / center_freq)
        CPI_s                 % Coherent processing interval in seconds
        
        % --- Derived quantities ---
        NumSamples            % Number of time samples in the waveform
        ChirpRate_HzPerSec    % Chirp rate: BW / pulse_width (Hz/s)
        TimeBandwidthProduct  % BW * pulse_width (dimensionless)
        RangeResolution_m     % Theoretical range resolution: c / (2 * BW)
        
        % --- Generated outputs ---
        Waveform              % Complex baseband waveform (column vector, energy-normalized)
        TimeVector            % Time samples vector in seconds (column vector)
        FreqVector            % Baseband instantaneous frequency in Hz (centered at 0)
        FreqVectorAbsolute    % Absolute instantaneous frequency in Hz (centered at carrier)
        ACF                   % Normalized autocorrelation function
        MatchedFilter         % Frequency-domain matched filter for pulse compression
        pcFftSize             % FFT size used for pulse compression
    end
    
    % Public Methods
    methods
        function obj = WaveformGenerator(wf_struct)
            % Constructor: build waveform generator from a parameter struct
            %
            % Input:
            %   wf_struct - Structure with waveform parameters. Required fields:
            %       .pulse_width_s    - Pulse width (seconds)
            %       .bw_hz            - Chirp bandwidth (Hz)
            %       .sample_freq_hz   - Sampling rate (Hz)
            %
            %     Required for matched filter sizing:
            %       .prf_hz OR .pri_s  - Pulse repetition frequency/interval
            %
            %     Optional fields:
            %       .waveform_type    - 'LFM' (default), 'NLFM', or 'TANNLFM'
            %       .center_freq_hz   - Carrier frequency (default: 400e6)
            %       .window_type      - Amplitude taper (default: 'none')
            %       .nlfm_parameter   - NLFM non-linearity, 0-1 (default: 0.5)
            %       .a_tanfm          - TANNLFM mixing ratio (default: 0.5)
            %       .g_tanfm          - TANNLFM tangent steepness (default: 0.5)
            %       .up_or_down       - Chirp direction, 0=up, 1=down (default: 0)
            %       .pulse_duty       - Duty cycle
            %       .rx_duration_s    - Receive window duration
            %       .lambda_m         - Wavelength (computed from center_freq if absent)
            %       .cpi_s            - Coherent processing interval
            
            c = 299792458; % Speed of light (m/s)
            
            % =============================================================
            % 1. Validate required fields
            % =============================================================
            required_fields = {'pulse_width_s', 'bw_hz', 'sample_freq_hz'};
            for i = 1:length(required_fields)
                if ~isfield(wf_struct, required_fields{i})
                    error('WaveformGenerator:MissingField', ...
                        'Required field "%s" missing from waveform structure.', required_fields{i});
                end
            end
            
            % =============================================================
            % 2. Set primary waveform parameters
            % =============================================================
            obj.PulseWidth_s  = wf_struct.pulse_width_s;
            obj.Bandwidth_Hz  = wf_struct.bw_hz;
            obj.SampleRate_Hz = wf_struct.sample_freq_hz;
            
            % Waveform type (default: LFM)
            if isfield(wf_struct, 'waveform_type')
                obj.WaveformType = upper(wf_struct.waveform_type);
            else
                obj.WaveformType = 'LFM';
            end
            
            % Amplitude window (default: none / rectangular)
            if isfield(wf_struct, 'window_type')
                obj.WindowType = wf_struct.window_type;
            else
                obj.WindowType = 'none';
            end
            
            % =============================================================
            % 3. Set NLFM parameters
            % =============================================================
            % Power-law NLFM non-linearity control: 0 = linear, 1 = strongly curved
            if isfield(wf_struct, 'nlfm_parameter')
                obj.NLFMParameter = wf_struct.nlfm_parameter;
            else
                obj.NLFMParameter = 0.5;
            end
            
            % =============================================================
            % 4. Set TANNLFM parameters
            % =============================================================
            obj.TanNLFMParams = struct();
            
            % a_tanfm: controls the mix between tangent FM and linear FM
            %   0 = pure LFM, 1 = pure tangent FM, 0.5 = 50/50 blend
            if isfield(wf_struct, 'a_tanfm')
                obj.TanNLFMParams.a_tanfm = wf_struct.a_tanfm;
            else
                obj.TanNLFMParams.a_tanfm = 0.5;
            end
            
            % g_tanfm: controls what proportion of the tangent curve is used
            %   higher values = steeper frequency transitions at pulse edges
            if isfield(wf_struct, 'g_tanfm')
                obj.TanNLFMParams.g_tanfm = wf_struct.g_tanfm;
            else
                obj.TanNLFMParams.g_tanfm = 0.5;
            end
            
            % up_or_down: chirp direction (0 = upward sweep, 1 = downward sweep)
            if isfield(wf_struct, 'up_or_down')
                obj.TanNLFMParams.up_or_down = wf_struct.up_or_down;
            else
                obj.TanNLFMParams.up_or_down = 0;
            end
            
            % =============================================================
            % 5. Set system-level parameters
            % =============================================================
            % Center frequency (stored for reference and plotting; NOT used
            % in baseband phase computation)
            if isfield(wf_struct, 'center_freq_hz')
                obj.CenterFrequency_Hz = wf_struct.center_freq_hz;
            else
                obj.CenterFrequency_Hz = 400e6;
            end
            
            % PRF / PRI (needed for matched filter FFT sizing)
            if isfield(wf_struct, 'prf_hz')
                obj.PRF_Hz = wf_struct.prf_hz;
                obj.PRI_s  = 1 / wf_struct.prf_hz;
            elseif isfield(wf_struct, 'pri_s')
                obj.PRI_s  = wf_struct.pri_s;
                obj.PRF_Hz = 1 / wf_struct.pri_s;
            else
                warning('WaveformGenerator:NoPRF', ...
                    'No PRF or PRI provided. Matched filter FFT size cannot be computed.');
            end
            
            % Optional system parameters
            if isfield(wf_struct, 'pulse_duty')
                obj.PulseDuty = wf_struct.pulse_duty;
            end
            if isfield(wf_struct, 'rx_duration_s')
                obj.RxDuration_s = wf_struct.rx_duration_s;
            end
            if isfield(wf_struct, 'cpi_s')
                obj.CPI_s = wf_struct.cpi_s;
            end
            
            % Wavelength: use explicit value if provided, otherwise derive from center freq
            if isfield(wf_struct, 'lambda_m')
                obj.Lambda_m = wf_struct.lambda_m;
            else
                obj.Lambda_m = c / obj.CenterFrequency_Hz;
            end
            
            % =============================================================
            % 6. Compute derived quantities
            % =============================================================
            obj.NumSamples          = ceil(obj.PulseWidth_s * obj.SampleRate_Hz);
            obj.ChirpRate_HzPerSec  = obj.Bandwidth_Hz / obj.PulseWidth_s;
            obj.TimeBandwidthProduct = obj.PulseWidth_s * obj.Bandwidth_Hz;
            obj.RangeResolution_m   = c / (2 * obj.Bandwidth_Hz);
            
            if obj.TimeBandwidthProduct < 5
                warning('WaveformGenerator:LowTimeBandwidth', ...
                    'Time-bandwidth product (%.1f) is low. Consider increasing for better pulse compression.', ...
                    obj.TimeBandwidthProduct);
            end
            
            % =============================================================
            % 7. Generate waveform, matched filter, and ACF
            % =============================================================
            obj.generateWaveform();
            obj.computeMatchedFilter();
            obj.computeACF();
        end
        
        % Waveform Generation
        function generateWaveform(obj)
            % Generate baseband IQ waveform based on WaveformType
            %
            % All waveform types produce a frequency sweep centered at 0 Hz
            % (baseband), sweeping from -BW/2 to +BW/2. The carrier frequency
            % is NOT included in the phase. This is essential for compatibility
            % with baseband signal processing (matched filtering, Doppler, etc.)
            
            % Time vector: column vector of sample times
            obj.TimeVector = (0:obj.NumSamples-1)' / obj.SampleRate_Hz;
            
            % Bandwidth with chirp direction applied
            bw_hz = obj.Bandwidth_Hz;
            if isfield(obj.TanNLFMParams, 'up_or_down') && obj.TanNLFMParams.up_or_down == 1
                bw_hz = -bw_hz;  % Negate bandwidth for downward chirp
            end
            
            % Generate baseband instantaneous frequency and phase
            switch upper(obj.WaveformType)
                case 'LFM'
                    [obj.FreqVector, phase] = obj.generateLFM(bw_hz);
                    
                case 'NLFM'
                    [obj.FreqVector, phase] = obj.generateNLFM(bw_hz);
                    
                case 'TANNLFM'
                    [obj.FreqVector, phase] = obj.generateTANNLFM(bw_hz);
                    
                otherwise
                    error('WaveformGenerator:InvalidWaveformType', ...
                        'Invalid waveform type "%s". Supported: LFM, NLFM, TANNLFM.', obj.WaveformType);
            end
            
            % Store absolute frequency for plotting (baseband freq + carrier)
            obj.FreqVectorAbsolute = obj.FreqVector + obj.CenterFrequency_Hz;
            
            % Generate complex baseband waveform from phase
            obj.Waveform = exp(1j * phase);
            
            % Apply amplitude window (for sidelobe shaping)
            obj.applyWindow();
            
            % Normalize waveform to unit energy
            % This ensures consistent SNR calculations regardless of pulse width
            % or sampling rate. After normalization: sum(|waveform|^2) = 1
            obj.Waveform = obj.Waveform / sqrt(sum(abs(obj.Waveform).^2));
        end
        
        % Matched Filter
        function computeMatchedFilter(obj)
            % Compute frequency-domain matched filter for pulse compression
            %
            % The matched filter is the time-reversed, complex conjugate of the
            % transmit waveform, transformed to the frequency domain. This is the
            % optimal linear filter for maximizing SNR in white Gaussian noise.
            %
            % FFT size is chosen as the next power of 2 >= num_samples_pri to
            % ensure efficient FFT computation and avoid circular convolution
            % artifacts when used with receive data of length num_samples_rx.
            %
            % Normalization by sqrt(num_samples_tx) ensures that pulse compression
            % gain is consistent across different pulse widths / PRFs, which is
            % important for maintaining uniform CFAR threshold performance.
            
            obj.Waveform = obj.Waveform(:); % Ensure column vector
            
            if isempty(obj.PRF_Hz) || isempty(obj.SampleRate_Hz)
                warning('WaveformGenerator:CannotComputeMF', ...
                    'PRF or SampleRate not set. Skipping matched filter computation.');
                return;
            end
            
            num_samp_pri = round(obj.SampleRate_Hz / obj.PRF_Hz);
            num_samp_tx  = round(obj.SampleRate_Hz * obj.PulseWidth_s);
            
            % FFT size: next power of 2 >= num_samples_pri
            % This must be >= num_samp_rx + num_samp_tx - 1 to avoid circular
            % convolution wrap-around. Since num_samp_pri = num_samp_rx + num_samp_tx,
            % nextpow2(num_samp_pri) satisfies this requirement.
            obj.pcFftSize = 2^(nextpow2(num_samp_pri));
            
            % Time-domain matched filter: time-reversed conjugate of waveform
            time_domain_mf = flipud(conj(obj.Waveform));
            
            % Transform to frequency domain and normalize
            obj.MatchedFilter = fft(time_domain_mf, obj.pcFftSize) ./ sqrt(num_samp_tx);
        end
        
        % Autocorrelation Function
        function computeACF(obj)
            % Compute the normalized autocorrelation function (ACF)
            %
            % The ACF characterizes the waveform's ability to resolve targets
            % in range. Key properties:
            %   - Main lobe width: determines range resolution (narrower = better)
            %   - Sidelobe levels: determines ability to detect weak targets
            %     near strong ones (lower sidelobes = better)
            %   - The ACF of the transmit waveform equals the output of the
            %     matched filter when the input is the transmit waveform itself
            %
            % Computed via FFT-based correlation (Wiener-Khinchin theorem):
            %   ACF = IFFT( FFT(x) .* conj(FFT(x)) )
            
            n = length(obj.Waveform);
            % Zero-pad to avoid circular correlation artifacts
            nfft = 2^nextpow2(2*n - 1);
            
            % Correlation via frequency domain multiplication
            X_freq = fft(obj.Waveform, nfft);
            acf_raw = ifft(X_freq .* conj(X_freq));
            
            % Center the ACF so zero-lag is in the middle
            acf_centered = fftshift(acf_raw);
            
            % Extract the meaningful portion (length 2n-1 centered)
            center = floor(nfft/2) + 1;
            half_len = floor(n/2);
            obj.ACF = acf_centered((center - half_len):(center + half_len - 1));
            
            % Normalize peak to 1
            obj.ACF = obj.ACF / max(abs(obj.ACF));
        end
        
        % Plotting: Waveform characteristics
        function plotWaveform(obj)
            % Plot waveform in time domain: real/imag, magnitude/phase,
            % and instantaneous frequency
            
            figure('Position', [100, 100, 1000, 800]);
            
            % --- Real and Imaginary parts ---
            subplot(3, 1, 1);
            plot(obj.TimeVector * 1e6, real(obj.Waveform), 'b', ...
                 obj.TimeVector * 1e6, imag(obj.Waveform), 'r--');
            grid on;
            title([obj.WaveformType, ' Waveform']);
            xlabel('Time (\mus)');
            ylabel('Amplitude');
            legend('Real', 'Imaginary');
            
            % --- Magnitude and Phase ---
            subplot(3, 1, 2);
            yyaxis left;
            plot(obj.TimeVector * 1e6, abs(obj.Waveform), 'b');
            ylabel('Magnitude');
            yyaxis right;
            plot(obj.TimeVector * 1e6, angle(obj.Waveform), 'r');
            ylabel('Phase (rad)');
            grid on;
            title('Magnitude and Phase');
            xlabel('Time (\mus)');
            
            % --- Instantaneous Frequency (baseband) ---
            subplot(3, 1, 3);
            plot(obj.TimeVector * 1e6, obj.FreqVector / 1e6, 'g');
            grid on;
            title('Baseband Instantaneous Frequency');
            xlabel('Time (\mus)');
            ylabel('Frequency (MHz)');
            
            sgtitle([obj.WaveformType, ' Waveform Characteristics'], 'FontWeight', 'bold');
        end
        
        % Plotting: Waveform in PRI context
        function plotWaveformInPRI(obj)
            % Plot the waveform within the full PRI, showing the transmit
            % and receive windows
            
            if isempty(obj.PRI_s)
                error('WaveformGenerator:NoPRI', ...
                    'PRI not defined. Cannot plot waveform in PRI context.');
            end
            
            % Build full-PRI time and signal vectors
            pri_samples = round(obj.PRI_s * obj.SampleRate_Hz);
            pri_time    = (0:pri_samples-1)' / obj.SampleRate_Hz;
            wf_len      = min(length(obj.Waveform), pri_samples);
            
            full_signal       = zeros(pri_samples, 1);
            full_signal(1:wf_len) = obj.Waveform(1:wf_len);
            
            full_freq         = zeros(pri_samples, 1);
            freq_len          = min(length(obj.FreqVectorAbsolute), pri_samples);
            full_freq(1:freq_len) = obj.FreqVectorAbsolute(1:freq_len);
            
            figure('Position', [100, 100, 1000, 800]);
            
            % --- Amplitude with Tx/Rx window shading ---
            subplot(3, 1, 1);
            plot(pri_time * 1e3, abs(full_signal), 'b');
            grid on;
            title([obj.WaveformType, ' Waveform Amplitude in PRI']);
            xlabel('Time (ms)');
            ylabel('Amplitude');
            xlim([0, obj.PRI_s * 1e3]);
            
            hold on;
            y_max = max(abs(full_signal)) * 1.1;
            tx_end_ms = obj.PulseWidth_s * 1e3;
            rx_end_ms = obj.PRI_s * 1e3;
            % Shade transmit window
            fill([0, tx_end_ms, tx_end_ms, 0], [0, 0, y_max, y_max], ...
                 'g', 'FaceAlpha', 0.2);
            text(tx_end_ms/2, y_max*0.9, 'Tx', 'HorizontalAlignment', 'center');
            % Shade receive window
            fill([tx_end_ms, rx_end_ms, rx_end_ms, tx_end_ms], [0, 0, y_max, y_max], ...
                 'b', 'FaceAlpha', 0.1);
            text((tx_end_ms + rx_end_ms)/2, y_max*0.9, 'Rx', 'HorizontalAlignment', 'center');
            hold off;
            
            % --- Real and Imaginary parts ---
            subplot(3, 1, 2);
            plot(pri_time * 1e3, real(full_signal), 'b', ...
                 pri_time * 1e3, imag(full_signal), 'r--');
            grid on;
            title('Real and Imaginary Parts');
            xlabel('Time (ms)');
            ylabel('Amplitude');
            legend('Real', 'Imaginary');
            xlim([0, obj.PRI_s * 1e3]);
            
            % --- Instantaneous Frequency (absolute, with carrier) ---
            subplot(3, 1, 3);
            plot(pri_time * 1e3, full_freq / 1e6, 'g');
            grid on;
            title('Instantaneous Frequency (Absolute)');
            xlabel('Time (ms)');
            ylabel('Frequency (MHz)');
            xlim([0, obj.PRI_s * 1e3]);
            ylim([(obj.CenterFrequency_Hz - obj.Bandwidth_Hz/2), ...
                  (obj.CenterFrequency_Hz + obj.Bandwidth_Hz/2)] / 1e6);
            
            % Add zoom inset if pulse is much shorter than PRI
            if obj.PulseWidth_s < obj.PRI_s / 10
                axes('Position', [0.6, 0.7, 0.3, 0.2]);
                plot(pri_time(1:wf_len) * 1e6, abs(full_signal(1:wf_len)), 'b');
                grid on;
                title('Zoom on Active Pulse');
                xlabel('Time (\mus)');
                ylabel('Amplitude');
                xlim([0, obj.PulseWidth_s * 1e6]);
            end
            
            sgtitle([obj.WaveformType, ' Waveform in PRI'], 'FontWeight', 'bold');
        end
        
        % Plotting: Autocorrelation function
        function plotACF(obj)
            % Plot the autocorrelation function in dB and phase
            %
            % What to look for:
            %   - Main lobe width: determines minimum separable target spacing
            %   - Sidelobe levels: determines ability to detect weak targets
            %     adjacent to strong ones
            %   - Shape symmetry: asymmetry may indicate waveform distortion
            
            n = length(obj.ACF);
            delay_vector = (-(n-1)/2:(n-1)/2) / obj.SampleRate_Hz;
            
            figure('Position', [100, 100, 1000, 700]);
            
            % --- Magnitude in dB ---
            subplot(2, 1, 1);
            acf_db = 20 * log10(abs(obj.ACF) + eps);
            plot(delay_vector * 1e6, acf_db);
            grid on;
            title('Autocorrelation Function (Magnitude)');
            xlabel('Delay (\mus)');
            ylabel('Magnitude (dB)');
            ylim([max(acf_db) - 60, max(acf_db) + 1]);
            
            % --- Phase ---
            subplot(2, 1, 2);
            plot(delay_vector * 1e6, unwrap(angle(obj.ACF)));
            grid on;
            title('Autocorrelation Function (Phase)');
            xlabel('Delay (\mus)');
            ylabel('Phase (rad)');
            
            sgtitle([obj.WaveformType, ' Waveform ACF'], 'FontWeight', 'bold');
        end
    end
    
    % =====================================================================
    % Private Methods
    % =====================================================================
    methods (Access = private)
        
        % LFM: Linear Frequency Modulated chirp
        function [freq_vec, phase] = generateLFM(obj, bw_hz)
            % Generate a linear chirp sweeping from -BW/2 to +BW/2 (baseband)
            %
            % For LFM, the instantaneous frequency is a linear ramp:
            %   f(t) = -BW/2 + (BW/T) * t
            %
            % The phase is the integral of frequency:
            %   phi(t) = 2*pi * (-BW/2 * t + (BW/(2T)) * t^2)
            %
            % This is computed analytically (closed-form) for LFM since
            % the integral of a linear function has an exact solution.
            
            chirp_rate = bw_hz / obj.PulseWidth_s;  % Hz/s
            
            % Baseband instantaneous frequency: linear ramp from -BW/2 to +BW/2
            freq_vec = -bw_hz/2 + chirp_rate * obj.TimeVector;
            
            % Phase: analytic integral of baseband frequency
            phase = 2*pi * ((-bw_hz/2) * obj.TimeVector + ...
                            (chirp_rate/2) * obj.TimeVector.^2);
        end
        
        % NLFM: Power-law Non-Linear FM
        function [freq_vec, phase] = generateNLFM(obj, bw_hz)
            % Generate NLFM chirp using a power-law frequency trajectory
            %
            % The frequency trajectory is: f(t) = -BW/2 + BW * (t/T)^alpha
            % where alpha controls the non-linearity:
            %   alpha = 1  -> linear (same as LFM)
            %   alpha > 1  -> frequency dwells longer at low frequencies,
            %                  sweeps faster through high frequencies
            %
            % The NLFMParameter (0 to 1) maps to alpha (1 to 3):
            %   0.0 -> alpha = 1.0 (linear)
            %   0.5 -> alpha = 2.0 (quadratic)
            %   1.0 -> alpha = 3.0 (cubic)
            %
            % Phase is computed via numerical integration (cumulative
            % trapezoidal) since the integral of t^alpha has no advantage
            % being computed analytically here and cumtrapz keeps the
            % approach consistent with TANNLFM.
            
            % Map non-linearity parameter [0, 1] to exponent [1, 3]
            alpha = 1 + obj.NLFMParameter * 2;
            
            % Normalized time: 0 to 1 over the pulse
            t_norm = obj.TimeVector / obj.PulseWidth_s;
            
            % Baseband frequency trajectory: sweeps from -BW/2 to +BW/2
            freq_vec = -bw_hz/2 + bw_hz * (t_norm .^ alpha);
            
            % Phase: numerical integral of baseband frequency
            phase = 2*pi * cumtrapz(obj.TimeVector, freq_vec);
        end
        
        % TANNLFM: Tangent/Linear hybrid Non-Linear FM
        function [freq_vec, phase] = generateTANNLFM(obj, bw_hz)
            % Generate TANNLFM chirp: a blend of tangent FM and linear FM
            %
            % The instantaneous frequency is a weighted sum of two components:
            %   f(t) = (BW/2) * [a * tanFM(t) + (1-a) * linFM(t)]
            %
            % where:
            %   tanFM(t) = tan(2*g*t/T) / tan(g)    (tangent component)
            %   linFM(t) = 2*t/T                      (linear component)
            %   a = mixing parameter (0 = pure LFM, 1 = pure tangent)
            %   g = steepness of tangent curve
            %   t is centered around 0 (symmetric pulse)
            %
            % The tangent component spends more time at frequencies near the
            % band edges and sweeps quickly through the center, which naturally
            % tapers the spectral energy and reduces range sidelobes without
            % an explicit amplitude window (at some cost in SNR and resolution).
            %
            % Time is centered around zero for symmetric frequency modulation.
            
            a = obj.TanNLFMParams.a_tanfm;
            g = obj.TanNLFMParams.g_tanfm;
            
            % Center the sample indices around zero for symmetric modulation
            k = (0:obj.NumSamples-1)';
            if rem(obj.NumSamples, 2) == 0
                % Even: center between two middle samples
                k = k - (max(k) + 1) / 2;
            else
                % Odd: center on the middle sample
                k = k - max(k) / 2;
            end
            
            % Convert centered indices to time in seconds
            t_centered = k / obj.SampleRate_Hz;
            
            % Tangent FM component: normalized tangent sweep
            % tan(2*g*t/T) sweeps through the tangent function symmetrically
            % Division by tan(g) normalizes so the frequency reaches +/- 1
            % at the pulse edges
            tanFM = a * tan(2 * g * t_centered / obj.PulseWidth_s) / tan(g);
            
            % Linear FM component: simple linear ramp from -1 to +1
            linFM = 2 * (1 - a) * t_centered / obj.PulseWidth_s;
            
            % Combined baseband instantaneous frequency
            % Scales to sweep from -BW/2 to +BW/2
            freq_vec = (bw_hz / 2) * (tanFM + linFM);
            
            % Phase: numerical integral of baseband frequency
            % Using cumtrapz for accuracy (consistent with NLFM approach)
            phase = 2*pi * cumtrapz(obj.TimeVector, freq_vec);
        end
        
        % Window generation
        function applyWindow(obj)
            % Apply an amplitude window to the waveform
            %
            % Windowing shapes the spectral sidelobes of the compressed pulse.
            % Trade-offs:
            %   - Lower sidelobes -> better weak target detection near strong targets
            %   - But: wider main lobe -> slightly degraded range resolution
            %   - And: reduced SNR (typically 1-2 dB loss vs rectangular window)
            %
            % Note: this window is applied to the transmit waveform BEFORE
            % the matched filter is built, making the result technically a
            % "mismatched filter" rather than a true matched filter.
            
            n = obj.NumSamples;
            
            switch lower(obj.WindowType)
                case 'none'
                    win = ones(n, 1);
                case 'hamming'
                    win = hamming(n);
                case 'hann'
                    win = hann(n);
                case 'blackman'
                    win = blackman(n);
                case 'kaiser'
                    win = kaiser(n, 4);       % Beta = 4 is a common choice
                case 'tukey'
                    win = tukeywin(n, 0.25);  % 25% cosine tapering at edges
                case 'taylor'
                    win = taylorwin(n, 5, -30);  % 5 nearly-constant sidelobes, -30 dB
                case 'chebyshev'
                    win = chebwin(n, 60);        % -60 dB equiripple sidelobes
                otherwise
                    warning('WaveformGenerator:UnknownWindow', ...
                        'Unknown window type "%s". Using rectangular (no window).', obj.WindowType);
                    win = ones(n, 1);
            end
            
            obj.Waveform = obj.Waveform .* win;
        end
    end
end