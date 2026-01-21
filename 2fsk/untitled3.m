clear all; close all; clc;

%% ==================== 1. 系统参数设置 ====================
M = 1000;               % 码元数量（测试用，可增加）
Ts = 0.001;             % 码元宽度(秒)
Rb = 1/Ts;              % 码元速率 = 1kHz
fc1 = 42000;            % 载波1频率 = 42kHz
fc2 = 48000;            % 载波2频率 = 48kHz
Fs = 200000;            % 采样频率 = 200kHz
dt = 1/Fs;              % 采样间隔
L = round(Fs/Rb);       % 每个码元的采样点数

% 时间向量
TotalT = M*Ts;          % 总时间
t = 0:dt:TotalT-dt;     % 时间向量

%% ==================== 傅里叶变换函数 ====================
% 傅里叶正变换函数
function [f, sf] = T2F(t, st)
    dt = t(2) - t(1);
    T = t(end) - t(1) + dt;
    N = length(st);
    df = 1/T;
    f = -N/2*df : df : N/2*df - df;
    sf = fft(st);
    sf = T/N * fftshift(sf);
end

%% ==================== 2. 生成基带信号 ====================
% 产生固定二进制序列（便于观察）
% 前10个比特固定，后面随机
fixed_bits = [1 0 1 1 0 0 1 0 1 0];
if M > 10
    rng(42); % 设置随机种子
    random_bits = randi([0, 1], 1, M-10);
    source_bits = [fixed_bits, random_bits];
else
    source_bits = fixed_bits(1:M);
end

% 扩展为矩形脉冲波形
baseband = repelem(source_bits, L);    % 基带信号
baseband_inv = 1 - baseband;           % 基带反相信号

%% ==================== 3. 生成载波信号（优化显示） ====================
% 为显示生成光滑的载波波形（使用更高采样率）
Fs_smooth = 10 * Fs;  % 提高10倍采样率用于显示
dt_smooth = 1/Fs_smooth;
t_smooth = 0:dt_smooth:0.0002;  % 只生成0.2ms的光滑载波

carrier1_smooth = cos(2*pi*fc1*t_smooth);
carrier2_smooth = cos(2*pi*fc2*t_smooth);

% 为调制生成载波信号
carrier1 = cos(2*pi*fc1*t);
carrier2 = cos(2*pi*fc2*t);

%% ==================== 4. 2FSK调制 ====================
modulated_signal = baseband .* carrier1 + baseband_inv .* carrier2;

%% ==================== 5. 信道传输（基于Eb/N0的噪声添加） ====================
% 测试多个Eb/N0值以获得误码率曲线
EbN0_dB_values = -10:2:20;  % 从-10dB到20dB
bit_error_rates = zeros(size(EbN0_dB_values));
demod_method = 'coherent';  % 解调方法：'coherent'或'noncoherent'

% 存储一个特定Eb/N0的解调结果用于波形显示
selected_EbN0_dB = 10;
selected_results = struct();

% 循环测试每个Eb/N0值
for snr_idx = 1:length(EbN0_dB_values)
    EbN0_dB = EbN0_dB_values(snr_idx);
    
    % 计算每个比特的能量（假设载波幅度为1）
    Es = Ts/2;  % 每个码元能量
    Eb = Es;    % 每个比特能量（二进制）
    
    % 将dB转换为线性值
    EbN0_linear = 10^(EbN0_dB/10);
    
    % 计算噪声功率谱密度
    N0 = Eb / EbN0_linear;
    
    % 计算噪声功率（对于实信号）
    noise_power = N0 * (Fs/2);
    
    % 生成高斯白噪声
    noise = sqrt(noise_power) * randn(size(modulated_signal));
    
    % 添加噪声
    noisy_signal = modulated_signal + noise;
    
    %% ==================== 6. 接收端解调处理 ====================
    demod_bits = zeros(1, M);
    correlation_values = zeros(2, M);  % 存储两个支路的相关值
    
    for i = 1:M
        % 提取当前码元对应的采样点
        start_idx = (i-1)*L + 1;
        end_idx = i*L;
        
        % 提取信号段
        segment = noisy_signal(start_idx:end_idx);
        
        % 相干解调：与两个载波做相关（匹配滤波）
        corr1 = sum(segment .* carrier1(start_idx:end_idx));
        corr2 = sum(segment .* carrier2(start_idx:end_idx));
        
        % 存储相关值
        correlation_values(1, i) = corr1;
        correlation_values(2, i) = corr2;
        
        % 判决：选择相关值更大的
        demod_bits(i) = (corr1 > corr2);
    end
    
    %% ==================== 7. 误码率计算 ====================
    error_bits = sum(source_bits ~= demod_bits);
    ber = error_bits / M;
    bit_error_rates(snr_idx) = ber;
    
    % 存储选定Eb/N0的结果用于波形显示
    if EbN0_dB == selected_EbN0_dB
        selected_results.noisy_signal = noisy_signal;
        selected_results.demod_bits = demod_bits;
        selected_results.correlation_values = correlation_values;
        selected_results.ber = ber;
        selected_results.error_bits = error_bits;
    end
end

%% ==================== 一、时域波形图 ====================

% 1.1 基带信号及时域反码波形图
figure('Name', '基带信号及时域反码波形图', 'Position', [100, 100, 800, 400]);
subplot(2,1,1);
plot(t*1000, baseband, 'b-', 'LineWidth', 1.5);
xlabel('时间 (ms)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title('基带信号', 'FontSize', 14, 'FontWeight', 'bold');
xlim([0, min(M, 10)*Ts*1000]); ylim([-0.2, 1.2]);
grid on;

subplot(2,1,2);
plot(t*1000, baseband_inv, 'r-', 'LineWidth', 1.5);
xlabel('时间 (ms)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title('基带反码信号', 'FontSize', 14, 'FontWeight', 'bold');
xlim([0, min(M, 10)*Ts*1000]); ylim([-0.2, 1.2]);
grid on;

% 1.2 载波1与载波2时域波形图（显示0.2ms，使用光滑波形）
figure('Name', '载波时域波形图', 'Position', [100, 100, 800, 400]);
subplot(2,1,1);
plot(t_smooth*1000, carrier1_smooth, 'b-', 'LineWidth', 1.5);
xlabel('时间 (ms)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title(sprintf('载波1 (f₁ = %.0f kHz) ', fc1/1000), 'FontSize', 14, 'FontWeight', 'bold');
xlim([0, 0.2]); grid on;

subplot(2,1,2);
plot(t_smooth*1000, carrier2_smooth, 'r-', 'LineWidth', 1.5);
xlabel('时间 (ms)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title(sprintf('载波2 (f₂ = %.0f kHz) ', fc2/1000), 'FontSize', 14, 'FontWeight', 'bold');
xlim([0, 0.2]); grid on;

% 1.3 2FSK信号时间波形分解图
figure('Name', '2FSK信号时间波形分解图', 'Position', [100, 100, 800, 800]);

% 生成2FSK的分解分量
component1 = baseband .* carrier1;   % s1(t)cosω1t
component2 = baseband_inv .* carrier2; % s2(t)cosω2t

% 只显示前3个码元以便清晰观察
display_symbols = 3;
display_samples = display_symbols * L;

% 子图(a)：2FSK信号
subplot(3,1,1);
plot(t(1:display_samples)*1000, modulated_signal(1:display_samples), 'b-', 'LineWidth', 1.5);
xlabel('时间 (ms)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title('(a) 2FSK信号', 'FontSize', 14, 'FontWeight', 'bold');
xlim([0, display_symbols*Ts*1000]); grid on;

% 子图(b)：s1(t)cosω1t 分量
subplot(3,1,2);
plot(t(1:display_samples)*1000, component1(1:display_samples), 'r-', 'LineWidth', 1.5);
xlabel('时间 (ms)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title('(b) s₁(t)·cos(ω₁t) 分量（对应"1"码元）', 'FontSize', 14, 'FontWeight', 'bold');
xlim([0, display_symbols*Ts*1000]); grid on;

% 子图(c)：s2(t)cosω2t 分量
subplot(3,1,3);
plot(t(1:display_samples)*1000, component2(1:display_samples), 'g-', 'LineWidth', 1.5);
xlabel('时间 (ms)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title('(c) s₂(t)·cos(ω₂t) 分量（对应"0"码元）', 'FontSize', 14, 'FontWeight', 'bold');
xlim([0, display_symbols*Ts*1000]); grid on;

sgtitle('图7-7：2FSK信号时间波形分解图', 'FontSize', 16, 'FontWeight', 'bold');

% 1.4 加噪后的2FSK信号波形
figure('Name', '加噪2FSK信号波形', 'Position', [100, 100, 800, 400]);
plot(t(1:display_samples)*1000, selected_results.noisy_signal(1:display_samples), 'b-', 'LineWidth', 1.5);
xlabel('时间 (ms)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title(sprintf('加噪2FSK信号 (Eb/N0 = %d dB)', selected_EbN0_dB), 'FontSize', 14, 'FontWeight', 'bold');
xlim([0, display_symbols*Ts*1000]); grid on;

% 1.5 相关值和解调结果
figure('Name', '相关值和解调结果', 'Position', [100, 100, 800, 600]);

% 显示相关值（前20个码元）
show_bits = min(20, M);
bit_indices = 1:show_bits;

% 相关值图
subplot(3,1,1);
bar(bit_indices, selected_results.correlation_values(1, 1:show_bits), 'b');
hold on;
bar(bit_indices, selected_results.correlation_values(2, 1:show_bits), 'r');
xlabel('码元序号', 'FontSize', 12);
ylabel('相关值', 'FontSize', 12);
title('两个支路的相关值', 'FontSize', 14, 'FontWeight', 'bold');
legend('支路1 (f₁)', '支路2 (f₂)', 'Location', 'best');
grid on;

% 判决阈值线
xline_threshold = zeros(1, length(bit_indices));
for i = 1:length(bit_indices)
    xline_threshold(i) = (selected_results.correlation_values(1,i) + selected_results.correlation_values(2,i))/2;
end
hold on;
plot(bit_indices, xline_threshold, 'k--', 'LineWidth', 1.5);
legend('支路1 (f₁)', '支路2 (f₂)', '判决阈值', 'Location', 'best');

% 发送和接收比特对比
subplot(3,1,2);
stem(bit_indices, source_bits(1:show_bits), 'b', 'LineWidth', 2, 'MarkerSize', 8);
xlabel('码元序号', 'FontSize', 12);
ylabel('比特值', 'FontSize', 12);
title('发送比特序列', 'FontSize', 14, 'FontWeight', 'bold');
ylim([-0.2, 1.2]); grid on;

subplot(3,1,3);
stem(bit_indices, selected_results.demod_bits(1:show_bits), 'r', 'LineWidth', 2, 'MarkerSize', 8);
xlabel('码元序号', 'FontSize', 12);
ylabel('比特值', 'FontSize', 12);
title('接收比特序列', 'FontSize', 14, 'FontWeight', 'bold');
ylim([-0.2, 1.2]); grid on;

% 标记错误比特
error_positions = find(source_bits(1:show_bits) ~= selected_results.demod_bits(1:show_bits));
hold on;
stem(error_positions, selected_results.demod_bits(error_positions), 'g', 'LineWidth', 3, 'MarkerSize', 10);
legend('正确接收', '错误接收', 'Location', 'best');

%% ==================== 二、频域频谱图 ====================

% 2.1 载波1与载波2频域频谱图
figure('Name', '载波频域频谱图', 'Position', [100, 100, 800, 600]);

% 载波1频谱
[f1, sf1] = T2F(t, carrier1);
subplot(3,1,1);
plot(f1/1000, abs(sf1), 'b-', 'LineWidth', 1.5);
xlabel('频率 (kHz)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title(sprintf('载波1频谱 (f₁ = %.0f kHz)', fc1/1000), 'FontSize', 14, 'FontWeight', 'bold');
xlim([-60, 60]); grid on;

% 载波2频谱
[f2, sf2] = T2F(t, carrier2);
subplot(3,1,2);
plot(f2/1000, abs(sf2), 'r-', 'LineWidth', 1.5);
xlabel('频率 (kHz)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title(sprintf('载波2频谱 (f₂ = %.0f kHz)', fc2/1000), 'FontSize', 14, 'FontWeight', 'bold');
xlim([-60, 60]); grid on;

% 载波频谱对比
subplot(3,1,3);
plot(f1/1000, abs(sf1), 'b-', 'LineWidth', 1.5); hold on;
plot(f2/1000, abs(sf2), 'r-', 'LineWidth', 1.5);
xlabel('频率 (kHz)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title('载波频谱对比', 'FontSize', 14, 'FontWeight', 'bold');
xlim([-60, 60]); ylim([0, max(abs(sf1))*1.1]);
legend('载波1', '载波2', 'Location', 'best');
grid on;

% 2.2 2FSK调制信号频域频谱图
figure('Name', '2FSK信号频谱图', 'Position', [100, 100, 800, 400]);

[f_fsk, sf_fsk] = T2F(t, modulated_signal);

% 40-50kHz详细频谱
plot(f_fsk/1000, abs(sf_fsk), 'b-', 'LineWidth', 1.5);
xlabel('频率 (kHz)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title('2FSK调制信号频谱', 'FontSize', 14, 'FontWeight', 'bold');
xlim([38, 52]); grid on;
hold on;

% 标记载波频率
plot([fc1/1000, fc1/1000], [0, max(abs(sf_fsk))], 'b--', 'LineWidth', 1);
plot([fc2/1000, fc2/1000], [0, max(abs(sf_fsk))], 'r--', 'LineWidth', 1);
legend('2FSK信号', sprintf('f₁=%.0fkHz', fc1/1000), sprintf('f₂=%.0fkHz', fc2/1000), 'Location', 'best');

% 2.3 加噪信号频谱图
figure('Name', '加噪2FSK信号频谱图', 'Position', [100, 100, 800, 400]);
[f_noisy, sf_noisy] = T2F(t, selected_results.noisy_signal);
plot(f_noisy/1000, abs(sf_noisy), 'b-', 'LineWidth', 1.5);
xlabel('频率 (kHz)', 'FontSize', 12);
ylabel('幅度', 'FontSize', 12);
title(sprintf('加噪2FSK信号频谱 (Eb/N0 = %d dB)', selected_EbN0_dB), 'FontSize', 14, 'FontWeight', 'bold');
xlim([38, 52]); grid on;
hold on;
plot([fc1/1000, fc1/1000], [0, max(abs(sf_noisy))], 'b--', 'LineWidth', 1);
plot([fc2/1000, fc2/1000], [0, max(abs(sf_noisy))], 'r--', 'LineWidth', 1);
legend('加噪2FSK信号', sprintf('f₁=%.0fkHz', fc1/1000), sprintf('f₂=%.0fkHz', fc2/1000), 'Location', 'best');

%% ==================== 三、误码率曲线 ====================

% 3.1 绘制误码率曲线
figure('Name', '2FSK系统误码率曲线', 'Position', [100, 100, 900, 600]);

% 理论误码率曲线（相干解调）
EbN0_dB_theory = -10:0.1:20;
EbN0_linear_theory = 10.^(EbN0_dB_theory/10);
theory_ber = 0.5 * erfc(sqrt(EbN0_linear_theory/2));

% 实测误码率曲线
semilogy(EbN0_dB_theory, theory_ber, 'r-', 'LineWidth', 2, 'DisplayName', '理论曲线（相干解调）');
hold on;
semilogy(EbN0_dB_values, bit_error_rates, 'bo-', 'LineWidth', 2, ...
    'MarkerSize', 8, 'MarkerFaceColor', 'b', 'DisplayName', '实测结果');

% 非相干解调理论曲线（作为参考）
theory_ber_nc = 0.5 * exp(-EbN0_linear_theory/2);
plot(EbN0_dB_theory, theory_ber_nc, 'g--', 'LineWidth', 1.5, 'DisplayName', '理论曲线（非相干解调）');

% 设置图形属性
xlabel('Eb/N0 (dB)', 'FontSize', 14);
ylabel('误码率 BER', 'FontSize', 14);
title('2FSK系统误码率性能曲线', 'FontSize', 16, 'FontWeight', 'bold');
legend('Location', 'best', 'FontSize', 12);
grid on;
set(gca, 'YScale', 'log');
ylim([1e-6, 1]);
xlim([-10, 20]);

% 添加参考线和标注
hold on;
plot([-10, 20], [1e-3, 1e-3], 'k:', 'LineWidth', 1);
plot([-10, 20], [1e-4, 1e-4], 'k:', 'LineWidth', 1);
plot([-10, 20], [1e-5, 1e-5], 'k:', 'LineWidth', 1);

% 标注典型点
text(8, 5e-3, 'BER=10^{-3}', 'FontSize', 12, 'BackgroundColor', 'white');
text(10, 1e-4, 'BER=10^{-4}', 'FontSize', 12, 'BackgroundColor', 'white');
text(12, 1e-5, 'BER=10^{-5}', 'FontSize', 12, 'BackgroundColor', 'white');

% 添加信息框
info_str = sprintf('系统参数:\nM=%d, Rb=%.0f bps\nFs=%.0f kHz\nf₁=%.0f kHz, f₂=%.0f kHz', ...
    M, Rb, Fs/1000, fc1/1000, fc2/1000);
annotation('textbox', [0.15, 0.7, 0.25, 0.15], 'String', info_str, ...
    'FontSize', 10, 'BackgroundColor', 'white', 'EdgeColor', 'black');

% 3.2 误码率性能总结表格
figure('Name', '误码率性能总结', 'Position', [100, 100, 600, 400]);

% 创建表格数据
table_data = cell(length(EbN0_dB_values), 4);
for i = 1:length(EbN0_dB_values)
    EbN0_linear = 10^(EbN0_dB_values(i)/10);
    theory_ber_val = 0.5 * erfc(sqrt(EbN0_linear/2));
    
    table_data{i, 1} = EbN0_dB_values(i);
    table_data{i, 2} = bit_error_rates(i);
    table_data{i, 3} = theory_ber_val;
    table_data{i, 4} = round(bit_error_rates(i) * M);
end

% 显示表格
uitable('Data', table_data, ...
    'ColumnName', {'Eb/N0(dB)', '实测BER', '理论BER', '错误比特数'}, ...
    'Position', [50, 50, 500, 300], ...
    'FontSize', 12);

title('误码率性能总结表', 'FontSize', 14, 'FontWeight', 'bold');

%% ==================== 四、系统性能分析 ====================
fprintf('========================================\n');
fprintf('          2FSK系统性能分析报告\n');
fprintf('========================================\n\n');

fprintf('1. 系统参数:\n');
fprintf('   传输比特数: %d\n', M);
fprintf('   码元速率: %.0f bps (Ts = %.3f ms)\n', Rb, Ts*1000);
fprintf('   采样频率: %.0f kHz\n', Fs/1000);
fprintf('   每个码元采样点数: %d\n', L);
fprintf('   载波频率: f₁ = %.0f kHz, f₂ = %.0f kHz\n', fc1/1000, fc2/1000);
fprintf('   频率间隔: Δf = %.0f kHz\n', abs(fc2-fc1)/1000);

fprintf('\n2. 带宽分析:\n');
channel_bw = (abs(fc2 - fc1) + 2*Rb);  % 信道带宽(Hz)
fprintf('   理论信道带宽: %.1f kHz\n', channel_bw/1000);
fprintf('   码元速率: %.0f bps\n', Rb);
fprintf('   频谱效率: %.4f bit/s/Hz\n', Rb/channel_bw);

fprintf('\n3. 误码率测试结果 (Eb/N0 = %d dB):\n', selected_EbN0_dB);
fprintf('   错误比特数: %d/%d\n', selected_results.error_bits, M);
fprintf('   误码率: %.6f (%.4f%%)\n', selected_results.ber, selected_results.ber*100);

% 理论误码率计算
Eb = Ts/2;
EbN0_linear_selected = 10^(selected_EbN0_dB/10);
theory_ber_selected = 0.5 * erfc(sqrt(EbN0_linear_selected/2));
fprintf('   理论误码率: %.6f\n', theory_ber_selected);

fprintf('\n4. 性能评估:\n');
if selected_results.ber == 0
    fprintf('   传输质量: 优秀 (无误码)\n');
elseif selected_results.ber < 0.001
    fprintf('   传输质量: 良好 (低误码率)\n');
elseif selected_results.ber < 0.01
    fprintf('   传输质量: 一般 (中等误码率)\n');
else
    fprintf('   传输质量: 较差 (高误码率)\n');
end

% 误码率与理论值比较
error_ratio = abs(selected_results.ber - theory_ber_selected) / theory_ber_selected;
if error_ratio < 0.1
    fprintf('   实测与理论值吻合度: 优秀 (误差 < 10%%)\n');
elseif error_ratio < 0.2
    fprintf('   实测与理论值吻合度: 良好 (误差 < 20%%)\n');
elseif error_ratio < 0.5
    fprintf('   实测与理论值吻合度: 一般 (误差 < 50%%)\n');
else
    fprintf('   实测与理论值吻合度: 较差 (误差 ≥ 50%%)\n');
end

fprintf('\n5. 系统容量分析:\n');
fprintf('   基于香农公式 C = B·log₂(1+SNR):\n');
for EbN0_dB = [0, 5, 10, 15, 20]
    SNR_linear = 10^(EbN0_dB/10);
    C = channel_bw * log2(1 + SNR_linear);
    fprintf('   Eb/N0 = %2d dB: 理论容量 = %.2f kbps\n', EbN0_dB, C/1000);
end
fprintf('   当前传输速率: %.2f kbps\n', Rb/1000);

fprintf('\n6. 增加信息量建议:\n');
fprintf('   a) 增加比特数 M (当前: %d)\n', M);
fprintf('   b) 提高码元速率 Rb (当前: %.0f bps)\n', Rb);
fprintf('   c) 使用更高阶调制 (如4FSK、8FSK)\n');
fprintf('   d) 采用信道编码技术\n');

fprintf('\n========================================\n');
fprintf('            仿真完成\n');
fprintf('========================================\n');

