%% [F8]线性卡尔曼滤波器：求解卡尔曼滤波的最优状态估计

%% 输入：系统矩阵 A，B； 协方差矩阵 Q_c，R_c； 测量矩阵 H_m；
%%     第k-1次的： 测量值 z； 后验估计误差协方差矩阵 P； 后验估计值 x_hat； 输入 u；
%% 输出：第k次的： 后验估计值 x_hat； 先验估计值 x_hat_minus； 后验估计误差协方差矩阵 P
function [x_hat, x_hat_minus, P] = f8_linear_kalman_filter(A, B, Q_c, R_c, H_m, z, x_hat, P, u)

    % 计算状态维度，n
    n = size(A, 1);
    % 计算先验状态估计
    x_hat_minus = A * x_hat + B * u;
    % 计算先验估计误差协方差矩阵
    P_minus = A * P * A' + Q_c;
    % 计算卡尔曼增益
    K = P_minus * H_m' / (H_m * P_minus * H_m' + R_c);
    % 更新后验估计
    x_hat = x_hat_minus + K * (z - H_m * x_hat_minus);
    % 更新后验估计误差协方差矩阵
    P = (eye(n) - K * H_m) * P_minus;
end
