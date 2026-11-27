%M45SNAPSHOTS  Snapshots for milestones 4-5: noise/SNR, Doppler, phase codes, passband.
root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'setupPaths.m'));
outDir = fullfile(root, 'out', 'figs');
app = MatchedFilterExplorer('Visible', 'off');
d = app.getCache().der;  t1 = 0.4 * d.PRI_s;

% noise on, -5 dB input SNR, echo partway in and at the peak
app.setParams(struct('noiseOn', true, 'snr_db', -5));
app.setLag(t1 - d.T_s/3);   app.snapshot(fullfile(outDir, 'm45_noise_partial.png'));
app.setLag(t1);             app.snapshot(fullfile(outDir, 'm45_noise_aligned.png'));

% strong + weak with Hamming: the -30 dB target appears
app.setParams(struct('noiseOn', false, 'mfWindow', 'hamming'));
app.applyTargetPreset('Strong + weak (sidelobe masking)');
app.setLag(app.getCache().sim.scene.tgt(2).delayWrapped_s);
app.snapshot(fullfile(outDir, 'm45_strongweak_hamming.png'));

% LFM Doppler coupling: 20 kHz
app.setParams(struct('mfWindow', 'none', 'fd_hz', 20e3));
app.applyTargetPreset('Single target');
app.snapshot(fullfile(outDir, 'm45_lfm_doppler_20kHz.png'));

% phase codes
app.setParams(struct('fd_hz', 0, 'modulation', 'PhaseCode', 'code', 'Barker', 'codeLen', 13));
app.applyTargetPreset('Single target');
d = app.getCache().der;  t1 = app.getCache().sim.scene.tgt(1).delayWrapped_s;
app.setParam('zoom', min(1, (t1 + 3*d.T_s)/d.PRI_s));
app.setLag(t1 - 4*d.T_s/13);  app.snapshot(fullfile(outDir, 'm45_barker13_partial.png'));
app.setLag(t1);               app.snapshot(fullfile(outDir, 'm45_barker13_aligned.png'));
app.setParams(struct('code', 'Frank', 'codeLen', 16));
app.setLag(app.getCache().sim.scene.tgt(1).delayWrapped_s);
app.snapshot(fullfile(outDir, 'm45_frank16_aligned.png'));

% passband: LFM, short pulse window so carrier cycles are visible
app.setParams(struct('modulation', 'LFM', 'zoom', 0.4, 'passband', true, 'fcRatio', 2));
app.applyTargetPreset('Single target');
t1 = app.getCache().sim.scene.tgt(1).delayWrapped_s;
app.setLag(t1);  app.snapshot(fullfile(outDir, 'm45_passband_lfm.png'));
app.setParams(struct('modulation', 'PhaseCode', 'code', 'Barker', 'codeLen', 13));
d = app.getCache().der;  t1 = app.getCache().sim.scene.tgt(1).delayWrapped_s;
app.setParam('zoom', min(1, (t1 + 3*d.T_s)/d.PRI_s));
app.setLag(t1);  app.snapshot(fullfile(outDir, 'm45_passband_barker13.png'));
app.close();
fprintf('Saved m45 snapshots to %s\n', outDir);
