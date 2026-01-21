clear all; close all; clc;

%% ==================== 1. 系统参数设置 ====================
M = 10000;              % 增加码元数量以获得更准确的误码率统计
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

%% ==================== 2. 生成基带信号 ====================
% 生成随机二进制序列
rng(42);  % 设置随机种子以便重现结果
source_bits = randi([0, 1], 1, M);

% 扩展为矩形脉冲波形
baseband = repelem(source_bits, L);    % 基带信号
baseband_inv = 1 - baseband;           % 基带反相信号

%% ==================== 3. 生成载波信号 ====================
% 载波1和载波2
carrier1 = cos(2*pi*fc1*t);
carrier2 = cos(2*pi*fc2*t);

%% ==================== 4. 2FSK调制 ====================
modulated_signal = baseband .* carrier1 + baseband_inv .* carrier2;

%% ==================== 5. 信道传输（基于Eb/N0添加噪声） ====================
EbN0_dB = 10;  % 每比特能量与噪声功率谱密度之比，单位dB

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

%% ==================== 6. 接收端解调处理（使用相关解调） ====================
% 相关解调：每个码元与两个载波做相关
demod_bits = zeros(1, M);

for i = 1:M
    % 提取当前码元对应的采样点
    start_idx = (i-1)*L + 1;
    end_idx = i*L;
    
    % 提取信号段
    segment = noisy_signal(start_idx:end_idx);
    
    % 与载波1做相关（匹配滤波）
    corr1 = sum(segment .* carrier1(start_idx:end_idx));
    
    % 与载波2做相关（匹配滤波）
    corr2 = sum(segment .* carrier2(start_idx:end_idx));
    
    % 判决：选择相关值更大的
    demod_bits(i) = (corr1 > corr2);
end

%% ==================== 7. 误码率计算 ====================
% 计算误码数
error_bits = sum(source_bits ~= demod_bits);
bit_error_rate = error_bits / M;

%% ==================== 8. 结果显示 ====================
fprintf('========== 2FSK系统参数 ==========\n');
fprintf('码元数量: %d\n', M);
fprintf('码元速率: %.0f Hz\n', Rb);
fprintf('码元宽度: %.3f ms\n', Ts*1000);
fprintf('采样频率: %.0f kHz\n', Fs/1000);
fprintf('载波频率1: %.0f kHz\n', fc1/1000);
fprintf('载波频率2: %.0f kHz\n', fc2/1000);
fprintf('每个码元采样点数: %d\n', L);
fprintf('Eb/N0: %.0f dB\n\n', EbN0_dB);

fprintf('========== 误码率分析 ==========\n');
fprintf('传输比特数: %d\n', M);
fprintf('错误比特数: %d\n', error_bits);
fprintf('误码率: %.6f (%.4f%%)\n', bit_error_rate, bit_error_rate*100);

% 计算理论误码率（相干解调2FSK）
theory_ber = 0.5 * erfc(sqrt(EbN0_linear/2));
fprintf('理论误码率: %.6f\n', theory_ber);

% 显示前10个比特对比
fprintf('\n前10个比特对比:\n');
for i = 1:min(10, M)
    fprintf('比特 %2d: 发送 %d -> 接收 %d', i, source_bits(i), demod_bits(i));
    if source_bits(i) ~= demod_bits(i)
        fprintf(' ✗\n');
    else
        fprintf(' ✓\n');
    end
end

%% ==================== 9. 不同Eb/N0下的性能测试 ====================
% 可选：测试不同Eb/N0下的误码率
fprintf('\n========== 不同Eb/N0下的性能测试 ==========\n');
EbN0_test = [0, 2, 4, 6, 8, 10, 12];  % dB

for i = 1:length(EbN0_test)
    % 重新生成噪声
    EbN0_linear_test = 10^(EbN0_test(i)/10);
    N0_test = Eb / EbN0_linear_test;
    noise_power_test = N0_test * (Fs/2);
    noise_test = sqrt(noise_power_test) * randn(size(modulated_signal));
    noisy_signal_test = modulated_signal + noise_test;
    
    % 解调
    demod_bits_test = zeros(1, M);
    for j = 1:M
        start_idx = (j-1)*L + 1;
        end_idx = j*L;
        segment = noisy_signal_test(start_idx:end_idx);
        corr1 = sum(segment .* carrier1(start_idx:end_idx));
        corr2 = sum(segment .* carrier2(start_idx:end_idx));
        demod_bits_test(j) = (corr1 > corr2);
    end
    
    % 计算误码率
    error_bits_test = sum(source_bits ~= demod_bits_test);
    ber_test = error_bits_test / M;
    
    % 理论值
    theory_ber_test = 0.5 * erfc(sqrt(EbN0_linear_test/2));
    
    fprintf('Eb/N0 = %2d dB: 实测BER = %.6f, 理论BER = %.6f\n', ...
        EbN0_test(i), ber_test, theory_ber_test);
end