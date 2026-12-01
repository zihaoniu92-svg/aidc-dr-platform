function plot_run(plantlog)
%PLOT_RUN Overview plot of one run: meter and IT power with the DR budget, cooling power, temperatures.
%   plot_run('results/smoke/plantlog.csv') or plot_run(T) with the table returned in run_platform(...).log
if ischar(plantlog) || isstring(plantlog)
    T = readtable(platform_path(char(plantlog)));
else
    T = plantlog;
end
d = T.t_s / 86400;
figure('Name', 'Platform run', 'Color', 'w');
tiledlayout(3, 1, 'TileSpacing', 'compact');

nexttile; hold on; box on;
plot(d, T.P_DC_kW, 'k', d, T.P_IT_kW, 'Color', [0.45 0.45 0.45]);
b = T.P_IT_budget_kW; b(b > 1e6) = NaN;
plot(d, b, 'r--');
if ismember('dr_target_kW', T.Properties.VariableNames), plot(d, T.dr_target_kW, 'b:'); end
ylabel('Power (kW)'); legend({'Meter P_{DC}', 'IT P_{IT}', 'IT budget', 'DR target'}, 'Location', 'best');

nexttile; hold on; box on;
plot(d, T.P_comp_kW, d, T.P_fan_kW, d, T.P_pump_kW, d, T.P_crah_fan_kW);
ylabel('Power (kW)'); legend({'Compressors', 'Tower fan', 'Pumps', 'CRAH fans'}, 'Location', 'best');

nexttile; hold on; box on;
plot(d, T.T_fws, d, T.T_chws, d, T.T_cws, d, T.T_zone, d, T.T_wb);
ylabel('Temperature (\circC)'); xlabel('Time (days from the start date)');
legend({'Warm-water supply', 'Chilled-water supply', 'Tower water', 'Data hall air', 'Outdoor wet bulb'}, 'Location', 'best');
end
