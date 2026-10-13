%% 参数设置
f = 93e9;   %中心频率
prf = 4e3; %重频
theta = 5;  %波束宽度
v = 40;     %飞行速度
H = 1000;   %飞行高度
nan = 16384; %方位向采样点数

%% 参数计算
c = 3e8;
lamb = c/f;
k = 2*pi*f/c;
t = [-nan/2:nan/2-1]/prf;

%% 回波仿真
x0 = 0;
s = exp(1j*2*k*sqrt(H.^2+(t*v-x0).^2)).*(abs(t*v-x0)/H<tand(theta/2));
figure(1)
plot(abs(s))

%% 全波合成孔径
sref =  fft(fftshift(exp(1j*pi*(-2*v.^2/lamb/H)*t.^2).*(abs(t*v)/H<tand(theta/2))));

s1 = ifft(fft(s).*sref);
figure(2)
plot(t*v,20*log10(abs(s1)))

%% 求和
nlen = 16;
nstep = nlen/4;
xlen = nlen*v/prf
t2 = [];
s2 = [];
for ii=1:nstep:nan+1-nlen
    t2 = [t2 t(ii)];
    s2 = [s2 sum(s(ii+[0:nlen-1]))];
end
figure(3)
plot(t2*v,20*log10(abs(s2)))

%% 第二次合成孔径
sref3 =  fft(fftshift(exp(1j*pi*(-2*v.^2/lamb/H)*t2.^2).*(abs(t2*v)/H<tand(theta/2/nlen*2))));

s3 = ifft(fft(s2).*sref3);
figure(4)
plot(t2*v,20*log10(abs(s2)))
hold on
plot(t2*v,20*log10(abs(s3)))
hold off
