% % 16发16收阵列布阵仿真，垂直航迹方向，布阵仿真
% % 根据测绘带宽指标要求确定子阵波束宽度，确定阵元数
%%中间是接收，两边是发射
clc
close all;
clear;
%% 参数设置
% 系统参数
c = 3e8;
fc = 93.6e9;
B = 800e6;
nf = 256;               % 距离向采样点数
fr = [-nf/2:nf/2-1]/nf*B;
kc = 2*pi*fc/c;
k = 2*pi*fr/c+kc;
PRF = 1000*50;

v = 41.7;               %150km/h
H = 5000;               % 飞行高度 (m)

% 几何参数
nt_ant = 24;            % 收发阵元数
nr_ant = 24;
d_xt = 60e-3;
d_xr = 60e-3/(nr_ant/2);

ww = ones(nt_ant,1)+rand(nt_ant,1)*0.0;
% ww = hanning(16).^0.00;
ww = ww/mean(ww);
dxt=d_xt.*ww;
xt_ant =cumsum(dxt);%fftshift
xt_ant=xt_ant-mean(xt_ant);%
yt_ant = xt_ant*0-0.025;

xr_ant = [-nt_ant/2*d_xt-d_xt+[0:nr_ant/2-1]*d_xr (nt_ant/2-1)*d_xt+[0:nr_ant/2-1]*d_xr];
%抽法1
xr_ant(2:2:end) = xr_ant(2:2:end)+d_xt;
xr_ant = sort(xr_ant);
xr_ant(2:2:end) = xr_ant(2:2:end)+d_xt*2;
xr_ant = xr_ant - min(xt_ant)-0.05;
xt_ant = xt_ant - min(xt_ant);
%抽法2
% xr_ant(2:3:end) = xr_ant(2:3:end)+d_xt;
% % xr_ant = sort(xr_ant);
% xr_ant(3:3:end) = xr_ant(3:3:end)+d_xt*2;
% xr_ant = xr_ant - min(xt_ant)-0.025;
% % xr_ant = xr_ant - min(xt_ant);
% xt_ant = xt_ant - min(xt_ant);

lengthmimo=xr_ant(end)-xr_ant(1)
diff(sort(xr_ant))
yr_ant = xr_ant*0+0.025;

figure(101);
plot(xt_ant,yt_ant,'*');
hold on
plot(xr_ant,yr_ant,'o');


[xt xr] = meshgrid(xt_ant,xr_ant);
x_eq = (xt+xr)/2;                   % x_eq(ri,ti),ri前八对应左侧阵元，后八位对应右侧阵元
% figure(102),plot(x_eq(:),'.')       %回波按等效位置排列
figure(103),plot(diff(sort(x_eq(:))),'.');title('等效阵元间距') % d_eq = 3.47mm
figure(101),plot(x_eq(:),x_eq(:)*0,'.');
hold off
grid on;ylim([-0.4,0.4])
% %% 子阵内单元天线方向图
% az = [-60:0.01:60];   %扫描范围
% % 天线方向图
% xopos = [-7.5:0.1:7.5]*1e-3;  % 测绘带宽要求波束宽度13.7°确定
% yopos = xopos*0;
% I0 = taylorwin(length(yopos),4,-30);
% I2 = hanning(length(yopos));
% for ii = 1:length(az)
%     far_az(ii) = sum((I0.').*exp(-1j*kc*xopos*sind(az(ii))));
% end
% figure(104);plot(az,20*log10(abs(far_az)));
% title('天线单元方向图')
% 
% %% 回波模拟  
% xpos = sort(x_eq(:));
% ypos = xpos*0;
% k = kc;
% % win = taylorwin(length(xpos),2,-25)
% win =hamming(length(xpos));
% phi = randn(length(xpos),1)*15/180*pi;
% Error_t =exp(-j*phi);
% A = 5+rand(length(xpos),1);
% figure,plot(20*log10(A))
% % 目标
% for az0 =[-10 -5 0 3 8]%-10:2:0
%     st = exp(1j*2*k*(xpos*sind(az0)));
%     for ii=1:length(az)
%         Ht =exp(-j*2*kc*(xpos*sind(az(ii)))).*win.^1;
%         sdata1(ii)=sum(A.*st.*Ht.*Error_t);% 幅相误差
%         sdata0(ii)=sum(st.*Ht);
%     end
%     figure(201),%hold on;
%     plot(az,20*log10(abs(sdata0))); % 阵因子
%     figure(202),hold on ;
%     plot(az,20*log10(abs(sdata0.*far_az.*far_az)));
%     grid on,
%     ylim([50,150])
%     pause(0.1)
%     figure(203),hold on ;
%     plot(az,20*log10(abs(sdata1.*far_az.*far_az)));
%     grid on,
%     ylim([50,150])
%     pause(0.1)
% end
% 
% 
% 
% 
% 
% 
%指向
f=93e9;%工作频率
fc=93e9;%设置相位时，参考的中心频率
%%
%方向图范围
az=[-60:0.001:60];
delta_el=0.01;
el=[-30:delta_el:30];
%% 仿真参数计算
kc=2*pi*fc/3e8;
lambd=3e8/f;
k=2*pi*f/3e8;
%%
%相位
% xpos=dengxiaoweizhi_a(:);
%ypos=dengxiaoweizhi_b(:).*0;

far_az=az*0;
% xpos0=[-8:0.1:8]*1e-3;
xpos0=[-4.5:0.1:4.5]*1e-3;
xpos00=xpos0(:);
ypos0=zeros(size(xpos00));
ypos00=ypos0(:);
% I0=taylorwin(length(xpos0),8,-50);%孙改
I0=taylorwin(length(xpos0),4,-30);%孙改
%I0=1；
for ii=1:length(az)
    far_az(ii)=sum(sum(sum(I0.*exp(-1j*k*xpos00*sind(az(ii))))));
end
figure(5)
plot(az,20*log10(abs(far_az)))
% load('far_az.mat','far_az')
title('单元方向图')
for az0=0:11:11 
    %% 修改角度
    %az0=5;
    el0=0;
    %% 设置幅度相位
    %相位
    xpos=sort(x_eq(:));%
    ypos=x_eq(:).*0;
    u0=sin(az0/180*pi);
    v0=sin(el0/180*pi);
    ps=2*kc*xpos*u0+2*kc*ypos*v0;
    %% 远场方向图计算
    I=exp(1j*ps).*hanning(length(xpos)).^0.5;%%
    far_az00=az*0;
    for ii=1:length(az)
        far_az00(ii)=sum(I.*exp(-1j*2*k*xpos*sind(az(ii))));%-1j*2*k*ypos*sind(el0)
    end
figure(4)
plot(az,20*log10(abs(far_az00)))%
title('阵因子')
xlabel('俯仰角度（°）')
ylabel('dB')
figure(6)
%plot(az,20*log10(abs(far_az00)))%
% hold on
plot(az,20*log10(abs(far_az00.*far_az.*far_az)));
hold on
% hold off
grid on
title('阵列俯仰方向图')
xlabel('俯仰角度（°）')
ylabel('dB')
pause(0.1)
end