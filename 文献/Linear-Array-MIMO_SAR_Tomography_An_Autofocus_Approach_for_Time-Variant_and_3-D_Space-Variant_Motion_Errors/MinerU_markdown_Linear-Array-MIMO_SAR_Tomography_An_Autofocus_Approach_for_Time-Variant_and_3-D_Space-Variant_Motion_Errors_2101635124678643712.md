# Linear-Array-MIMO SAR Tomography: An Autofocus Approach for Time-Variant and 3-D Space-Variant Motion Errors

Linghao Li , Graduate Student Member, IEEE, Zegang Ding , Senior Member, IEEE, 

Yan Wang , Member, IEEE, Wenbin Gao, Minkun Liu , Graduate Student Member, IEEE, 

Tianyi Zhang , Member, IEEE, Weiming Tian, and Tao Zeng , Member, IEEE 

Abstract— Linear-array multiple-input–multiple-output (LA-MIMO) synthetic aperture radar (SAR) can obtain 3-D radar images by only one pass. However, it is sensitive to time-variant measurement errors of curved track and time-variant attitude angles, meaning that autofocus processing for the LA-MIMO SAR tomography is necessary. The existing autofocus methods cannot be used to estimate the time-variant and 3-D space-variant motion errors (3-D SVME) of the LA-MIMO SAR. To solve this problem, a new autofocus approach based on multiple local autofocusing and the LA-MIMO SAR time-variant motion error estimation is proposed. First, the local motion error estimation based on the fast local spectral analysis (SPECAN) 3-D imaging and the maximum contrast optimization 2-D local autofocusing is performed to estimate the local time-variant motion errors. Then, based on the linear-array motion error model, the time-variant 3-D trajectory deviations of the array center and attitude angles are estimated by the weighted least square estimation (WLSE) to solve the 3-D SVMEs. Last, the 3-D fast factorized backprojection (FFBP) is performed to obtain the well-focused 3-D image of the whole beam. The proposed approach has been applied for the tomography of a new crawler-type unmanned-ground-vehicle (UGV) LA-MIMO SAR. Both the simulation and real data experiments verify the effectiveness of the proposed approach. 

Index Terms— 3-D imaging and autofocusing, 3-D spacevariant motion errors (3-D SVMEs), multiple-input–multipleoutput (MIMO) synthetic aperture radar (SAR). 

## I. INTRODUCTION

INEAR-ARRAY multi-input–multi-output synthetic 

Manuscript received April 15, 2021; revised July 9, 2021; accepted July 29, 2021. Date of publication August 12, 2021; date of current version January 17, 2022. This work was supported in part by the Key Program of the National Natural Science Foundation of China under Grant 11833001 and Grant 61931002, in part by the National Science Fund for Distinguished Young Scholars under Grant 61625103, and in part by the National Natural Science Foundation of China under Grant 61971042 and Grant 61971037. (Corresponding author: Yan Wang.) 

high-resolution radar images of the observed area day and night under all weather conditions [1], [2]. To obtain a 2-D aperture, the LA-MIMO radar [3], [4] is installed on a motion platform such as unmanned ground vehicles (UGVs) and unmanned aerial vehicles (UAVs). LA-MIMO SAR can obtain the high 2-D resolution by the wideband signal and synthetic aperture along motion direction like the single-channel SAR [5], [6] and obtain the high 3-D resolution by the multiple channels vertical to the track direction. Compared to the traditional 2-D SAR imaging, the 3-D imaging can overcome the layover and geometric distortion in the 2-D SAR images. Thus, the LA-MIMO SAR can be used in applications such as disaster warning [7], [8], reconnaissance [9], automotive sensing [10], and environmental monitoring [11]. 

The real trajectory of the antenna phase center (APC) of LA-MIMO SAR significantly deviates from the ideal trajectory because of the non-ideal motion of the platform, which causes the difficulty of the imaging. For example, the non-ideal motion of UGV is affected by uneven ground and simple power-transmission structure, and the non-ideal motion of UAV is affected by atmospheric turbulence. Because of the limitation of the load, size, and cost, the antenna elements of the LA-MIMO radar are always small especially for the unmanned platform LA-MIMO SAR. Thus, the 2-D antenna beam is wide. The wide beam can provide a wide imaging scene. Meanwhile, it also causes the difficulty of the imaging analyzed below. 

The LA-MIMO SAR tomography has two main challenges—complex time-variant motion errors and 3-D space-variant motion errors (3-D SVMEs). 

1) Complex Time-Variant Motion Errors: Unknown complex time-variant motion of the LA-MIMO radar causes the difficulty of the 3-D imaging and needs to be estimated. First, complex time-variant motion causes that the imaging algorithms based on the ideal uniform linear translational motion cannot be directly used in the 3-D focusing of the LA-MIMO SAR, such as 3-D chirp-scaling algorithm (CSA) [12] and 3-D range migration algorithm (RMA) [13]. In other words, to focusing the LA-MIMO SAR 3-D echoes with complex motion, the real trajectory of the APCs should be obtained before imaging. However, the accuracy of the measured trajectory and attitude of the LA-MIMO radar from the inertial measurement unit (IMU) cannot meet the requirement of the 3-D imaging, especially in the high waveband like Ku. For the UGV and UAV platforms with limited cost and load, there are always no high-precision IMU, resulting in more serious residual time-variant motion errors and hence defocusing of a 3-D image. Thus, autofocusing based on the echoes is necessary for the LA-MIMO SAR 3-D imaging. 

2) 3-D Space-Variant Motion Errors: The motion errors of LA-MIMO SAR are space-variant along three dimensions because of the wide beam, called 3-D SVMEs. The 3-D SVME cannot be estimated by the traditional autofocus methods of single-channel SAR imaging because they cannot sense the 3-D information. Thus, the traditional autofocus methods [14]–[17] cannot be applied for the LA-MIMO SAR tomography. Some 2-D imaging methods rely on the digital elevation model (DEM) to compensate the altitude-variant motion errors [18], [19]. However, they cannot work when the motion errors or the DEM are unknown. And they also fail to compensate the 3-D SVME in the case with layover effect, such as buildings, even if the motion errors and the DEM are precisely known. In addition, the motion errors in 2-D imaging are only along the slow time dimension in the single-channe imaging. However, in the 3-D imaging, the motion errors are distributed in a 2-D plane formed by 2-D sampling points along the slow time and the channels. Therefore, the autofocus technology based on the 3-D imaging data is necessary for LA-MIMO SAR. 

Although some autofocus methods for 3-D imaging have been reported, they cannot meet the required accuracy of the LA-MIMO SAR tomography with complex time-variant motion errors and 3-D SVME. To autofocus 3-D images, Yang et al. [20] proposed a multiple-channel map drift method to estimate the second-order phase errors of the 3-D images. However, it cannot adapt the 3-D SVME and the complex high-order time-variant motion errors. Fletcher et al. [21] used the minimum entropy autofocusing to estimate the 2-D phase errors in the 3-D imaging. However, it ignores the space-variant characteristic of the motion errors and cannot work in the LA-MIMO SAR with a wide beam because of the 3-D SVME. Wei et al. [22] and [23] proposed two autofocus approaches for linear array SAR 3-D imaging based on maximum sharpness autofocusing and obtain the well-focused 3-D images when the space-invariant phase error is added. However, it also does not adapt the 3-D SVME and the autofocus for the whole scene with unknown motion. An autofocus approach based on constant velocity error and constant yaw angle rate estimation is proposed in [24]. However, it cannot adapt the LA-MIMO SAR autofocus with the complex time-variant 3-D trajectory deviations and time-variant attitude angle errors. In summary, autofocusing of LA-MIMO SAR 3-D imaging data is still a challenge. 

In this article, we proposed an autofocus approach for LA-MIMO SAR tomography with the capability to correct the specific time-variant and 3-D SVMEs. The main ideas and contributions are as follows. 

1) An accurate LA-MIMO SAR motion error model is built with the consideration of the time-variant 3-D trajectory deviations of the array center and the two time-variant attitude angles. 

2) An autofocus approach for the LA-MIMO SAR tomography is proposed. The framework of the approach is primarily based on 3-D FFBP imaging for adapting the complex time-variant motion of the array, joint estimation of array center’s time-variant trajectory deviations, and time-variant attitude angles for adapting the 3-D SVMEs. 

3) A new UGV LA-MIMO SAR prototype system is built, with which a new tomography experiment is made, to verify the effectiveness of the proposed approach. This system, to the authors’ knowledge, is the first reported UGV LA-MIMO tomographic SAR. The proposed approach is used to autofocus the real data with unknown motion errors. 

The proposed method mainly consists of three steps. First, the 3-D FFBP of a sub-aperture is performed to coarsely focus the whole scene in the beam, and some local scenes are selected. Then, the local spectral analysis (SPECAN) 3-D imaging is used to fastly focus on the local 3-D images. Afterward, the time correlation and the 2-D maximum contrast optimization are used to estimate the positions and the local time-variant motion errors, respectively. Last, the time-variant motion parameters are estimated by the weighted least square estimation (WLSE) to obtain the estimated motion of the array. 

This article is organized as follows. Section II builds the models of motion and 3-D SVMEs. Section III discusses the proposed autofocus approach in detail. Section IV shows the simulation and real data processing of the new UGV LA-MIMO tomographic SAR. The study is summarized in Section V. 

## II. SIGNAL MODEL OF LA-MIMO SAR

## A. Geometric Model

The LA-MIMO radar has multiple input channels and multiple output channels and the channels are distributed along the direction of a line shown in Fig. 1. It has 16 transmitting channels and 16 receiving channels. The equivalent baseline of the LA-MIMO radar is about 1.2 m. The radar is installed on an unmanned vehicle and the array direction is perpendicular to the direction of motion. For example, the sketch map of the UGV LA-MIMO SAR geometry is shown in Fig. 2. To describe the geometry and the motion of the LA-MIMO radar and the APCs of the radar, three coordinate systems are established as follows. 

1) Array-Body Coordinate System: First, the 3-D Cartesian coordinate system of the array body is established named as array-body coordinate system (ABCS) and recorded as $O _ { b } - X _ { b } Y _ { b } Z _ { b }$ . Assume the linear-array direction is the $X _ { b } \mathrm { - a x i s . }$ , and the direction of the antenna beam center is the $Z _ { b } \mathrm { - a x i s }$ . The $Y _ { b } – \mathrm { a x i s }$ is perpendicular to the $X _ { b ^ { - } }$ and $Z _ { b } \mathrm { - a x e s }$ and they conform to the right-hand rule. $O _ { b }$ is the center of the array body. In the ABCS, the APC coordinate of the mth transmitting channel is $\mathbf { P } _ { T b , m } = [ x _ { T , m } ^ { \prime } , 0 , 0 ] ^ { T }$ , where $x _ { T , m } ^ { \prime }$ is the relative position of the mth transmitting antenna relative to the center of the linear array. In the same way, the APC coordinate of the nth receiving channel can be recorded as $\mathbf { P } _ { R b , n } = [ x _ { R , n } ^ { \prime } , 0 , 0 ] ^ { T }$ , where $x _ { R , n } ^ { \prime }$ is the relative position of the nth receiving antenna relative to the center of the linear array. The position coordinates $x _ { T , m } ^ { \prime } , \ x _ { R , n } ^ { \prime }$ and the position coordinates of equivalent centers are listed in Table I. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/93527b046a375331154ff5c03855c1e60ca010215dc54bc06e986c0dd435c9bd.jpg)



Fig. 1. Sketch map of the LA-MIMO radar.



TABLE I



POSITION COORDINATES OF ALL CHANNELS AND THE EQUIVALENT CENTERS IN THE ABCS


<table><tr><td>Channel type</td><td>Serial number</td><td>Position [cm]</td><td>Position interval [cm]</td></tr><tr><td rowspan="2">Transmitting channels</td><td>1-8</td><td>-62.01, -61.08, -60.15, ..., -55.50</td><td>0.93</td></tr><tr><td>9-16</td><td>55.50, 56.43, 57.36, ..., 62.01</td><td>0.93</td></tr><tr><td>Receiving channels</td><td>1-16</td><td>-55.50, -48.10, -40.70, ..., 55.50</td><td>7.40</td></tr><tr><td>Equivalent centers</td><td>1-256</td><td>-58.75, -58.29, -57.82, ..., 58.75</td><td>0.93</td></tr></table>

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/38ef7e63f80e40929bbed16329acbaa8bf2092d5eee68e3f28b58bf7f924693b.jpg)



Fig. 2. Example of LA-MIMO SAR tomography: UGV LA-MIMO SAR.


2) Array-Rotation Coordinate System: The LA-MIMO radar has attitude variance in the motion process. To describe the time-variant attitude of the array, array-rotation coordinate system (ARCS) is established and recorded as $O _ { r } - X _ { r } Y _ { r } Z _ { r }$ In ARCS, $O _ { r }$ is set at the array center same as $O _ { b } .$ . The $X _ { r }$ -axis is the ideal array direction of the LA-MIMO radar, and the $Y _ { r }$ -axis is the ideal motion direction of the LA-MIMO radar. And the $Z _ { r }$ -axis is perpendicular to $X _ { r ^ { - } }$ and $Y _ { r } .$ -axes and they conform to the right-hand rule. The attitude angles are defined as shown in Fig. 3, where α is the yaw angle, $\beta$ is the pitch angle, and $\gamma$ is the roll angle. The order of attitude angle transformation from ARCS ${ \cal O } _ { r } - X _ { r } Y _ { r } Z _ { \scriptscriptstyle r }$ to ABCS $O _ { b } - X _ { b } Y _ { b } Z _ { b }$ is roll angle, yaw angle, and pitch angle. And the transform process from ABCS to ARCS is as follows: 

$$
\mathbf {P} _ {T r, m} = \mathbf {H} \cdot \mathbf {P} _ {T b, m}\tag{1}
$$

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/e6e6958c8e05874bc9ffa65ca75177c43ebfff49a5cd35e70922fb2800b1a148.jpg)


where $\mathbf { P } _ { T r , m }$ is the APC coordinate of the mth transmitting channel in ARCS and H is the transform matrix shown in (2), as shown at the bottom of the next page. Because of the time-variant attitude angles, the transform matrix H is variant at different slow time $t _ { s }$ of the motion process. In the same way, the transform process of the nth receiving channel can be obtained as 


Fig. 3. Geometry of LA-MIMO SAR in ARCS.


$$
\mathbf {P} _ {R r, n} = \mathbf {H} \cdot \mathbf {P} _ {R b, n}\tag{3}
$$

where $\mathbf { P } _ { R r , n }$ is the APC coordinate of the nth receiving channel in ARCS. 

3) Array-Motion Coordinate System: Furthermore, the array-motion coordinate system (AMCS) is established to describe the translation of the array, by adding the motion trajectory of the array center on the basis of ARCS. And the ARCS is recorded as $O \mathrm { ~ - ~ } X Y Z$ . The directions of the $X , ~ Y -$ , and Z-axes are same as the direction of the $X _ { r ^ { - } } { . }$ $Y _ { r ^ { - } } ,$ and $Z _ { r } \mathrm { - a x e s } .$ respectively. The origin point $o$ is the position of the array center at the central time of the motion process. The array center is motion along the ideal trajectory under the assumption of ideal motion and along the real trajectory in practice, as shown in Fig. 4. Assume a point target ${ \bf P } _ { 0 }$ in the scene as shown in Fig. 4, and the position in AMCS is $( x _ { 0 } , y _ { 0 } , z _ { 0 } )$ . As we can see, the real trajectory of the 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/04b816725183743e73aa333a7c13f523ea0154e4bb9ced9af878a57477548ac9.jpg)



Fig. 4. Geometry of LA-MIMO SAR in AMCS.


LA-MIMO SAR is curved and it seriously deviates from the ideal straight trajectory. The real trajectory of the array center is recorded as 

$$
\mathbf {P} _ {c} (t _ {s}) = [ x _ {c} (t _ {s}), y _ {c} (t _ {s}), z _ {c} (t _ {s}) ] ^ {T}\tag{4}
$$

where $t _ { s }$ is slow time of the motion process. 

Thus, the APC coordinate of the mth transmitting channel in AMCS is 

$$
\mathbf {P} _ {T, m} (t _ {s}) = \mathbf {P} _ {T r, m} (t _ {s}) + \mathbf {P} _ {c} (t _ {s})\tag{5}
$$

and the APC coordinate of the nth receiving channel in AMCS is 

$$
\mathbf {P} _ {R, n} (t _ {s}) = \mathbf {P} _ {R r, n} (t _ {s}) + \mathbf {P} _ {c} (t _ {s}).\tag{6}
$$

For the point target $\mathbf { P } _ { 0 } .$ the two-way slant range history of the echo transmitted by the mth transmitting channel and received by the nth receiving channel is 

$$
R (t _ {s}, m, n; \mathbf {P} _ {0}) = R _ {T} (t _ {s}, m; \mathbf {P} _ {0}) + R _ {R} (t _ {s}, n; \mathbf {P} _ {0})\tag{7}
$$

where 

$$
R _ {T} (t _ {s}, m; \mathbf {P} _ {0}) = \| \mathbf {P} _ {T, m} (t _ {s}) - \mathbf {P} _ {0} \| _ {2}\tag{8}
$$

and 

$$
R _ {R} (t _ {s}, n; \mathbf {P} _ {0}) = \| \mathbf {P} _ {R, n} (t _ {s}) - \mathbf {P} _ {0} \| _ {2}.\tag{9}
$$

According to (7)–(9), the pitch angle $\beta$ does not affect the slant-range history. Therefore, five motion parameters are enough to determine the motion trajectories of all APCs and they are array center trajectory $x _ { c } ,$ y<sub>c</sub>, z<sub>c</sub>, yaw angle α, and roll angle γ , respectively. 

Because there is a fixed geometric relationship between the AMCS and the illumination scene, and the motion of the array including translation and rotation can be described in the AMCS, the 3-D imaging can be performed in the AMCS. 


TABLE II



SIMULATION PARAMETERS OF UGV LA-MIMO SAR


<table><tr><td>Parameter</td><td>Value</td><td>Unit</td></tr><tr><td>Waveband</td><td>Ku</td><td>-</td></tr><tr><td>Bandwidth</td><td>1</td><td>GHz</td></tr><tr><td>Number of transmitting/receiving channels</td><td>16/16</td><td>-</td></tr><tr><td>MIMO array length</td><td>1.2</td><td>m</td></tr><tr><td>Beamwidth</td><td>60</td><td>deg</td></tr><tr><td>Track length</td><td>4</td><td>m</td></tr><tr><td>Motion time</td><td>10</td><td>s</td></tr><tr><td>Slant range</td><td>60-280</td><td>m</td></tr></table>

4) Three-Dimensional Resolution and Quasi-Polar Coordinate System: The 3-D resolutions of the LA-MIMO SAR 3-D image are 3-D space-variant in Cartesian coordinate system because of the wide beam. Fortunately, the 3-D resolutions in quasi-polar coordinate grid (QPCG) are space-invariant. The three coordinates are slant-range r, cos $\vartheta _ { s } .$ , and cos $\vartheta _ { m } ,$ respectively, as shown in Fig. 4. $\vartheta _ { m }$ is the angle between the X-axis and the line of sight (LOS) called MIMO-squint angle, and $\vartheta _ { s }$ is the angle between the Y-axis and the LOS called SAR-squint angle. 

The 3-D resolutions of the LA-MIMO SAR 3-D image in QPCG are 

$$
\rho_ {r} = \frac {c}{2 B _ {r}}, \rho_ {\cos \vartheta_ {m}} = \frac {\lambda}{2 L _ {m}}, \rho_ {\cos \vartheta_ {s}} = \frac {\lambda}{2 L _ {s}}\tag{10}
$$

where $\rho _ { r } , \rho _ { \cos \vartheta _ { m } } ,$ and $\rho _ { \mathrm { c o s } \vartheta _ { s } }$ are the resolutions of the slant-range direction, MIMO-squint angle direction, and SAR-squint angle direction, respectively. c is the speed of light. $B _ { r }$ is the bandwidth of the signal. $L _ { m }$ is the baseline length of the array. $L _ { s }$ is the trajectory length of the array. The parameters of the UGV LA-MIMO radar system and the simulation are listed in Table II. In our simulation, the 3-D resolutions are about 0.15 m along the slant-range direction, 0.0077 along the cos $\vartheta _ { m }$ direction, and 0.0023 along the cos $\vartheta _ { s }$ direction. In addition, the 3-D space resolutions at the coordinate (0,0,140 m) in AMCS are about 1.08 m along the X-direction, 0.32 m along the Y-direction, and 0.15 m along the Z-direction, respectively. 

In addition, because of the space-invariant resolution in QPCG, the QPCG is a good choice for imaging to make the whole 3-D image conform to Nyquist sampling theorem with the least 3-D sampling points. The mapping between coordinate in quasi-polar grid and in AMCS is 

$$
\left\{ \begin{array}{l} r = \sqrt {x ^ {2} + y ^ {2} + z ^ {2}} \\ \cos \vartheta_ {s} = y / r, \cos \vartheta_ {m} = x / r. \end{array} \right.\tag{11}
$$

$$
\mathbf {H} = \left[ \begin{array}{c c c} \cos \alpha \cos \gamma & - \sin \gamma \sin \beta - \cos \gamma \cos \beta \sin \alpha & \cos \gamma \sin \alpha \sin \beta - \sin \gamma \cos \beta \\ \sin \alpha & \cos \alpha \cos \beta & - \cos \alpha \sin \beta \\ \cos \alpha \sin \gamma & \cos \gamma \sin \beta - \cos \beta \sin \alpha \sin \gamma & \cos \beta \cos \gamma + \sin \alpha \sin \sin \beta \end{array} \right]\tag{2}
$$

## B. Motion Error Model

The motion error of the LA-MIMO SAR is unknown without the high-precision IMU. Therefore, let us assume a situation that only an ideal trajectory can be used for imaging before autofocusing as 

$$
\mathbf {P} _ {c \_ i} (t _ {s}) = [ 0, V t _ {s}, 0 ] ^ {T}\tag{12}
$$

where V is the mean velocity of the array center. 

And the 3-D time-variant trajectory deviations of the array center and the all attitude angles are unknown. In other words, the initial attitude angles are equal to 0. Thus, the ideal coordinate in ARCS is 

$$
\mathbf {P} _ {T r \_ i, m} = \mathbf {P} _ {T b, m}\tag{13}
$$

$$
\mathbf {P} _ {R r \_ i, n} = \mathbf {P} _ {R b, n}.\tag{14}
$$

Thus, the ideal two-way slant-range history of ${ \bf P } _ { 0 }$ is 

$$
R _ {i} (t _ {s}, m, n; \mathbf {P} _ {0}) = R _ {T \_ i} (t _ {s}, m; \mathbf {P} _ {0}) + R _ {R \_ i} (t _ {s}, n; \mathbf {P} _ {0})\tag{15}
$$

where the transmitting-way slant-range history is 

$$
\begin{array}{l} R _ {T \_ i} (t _ {s}, m; \mathbf {P} _ {0}) = \| \mathbf {P} _ {T r \_ i, m} (t _ {s}) + \mathbf {P} _ {c \_ i} (t _ {s}) - \mathbf {P} _ {0} \| _ {2} \\ = \sqrt {\left(x _ {T , m} ^ {\prime} - x _ {0}\right) ^ {2} + (V t _ {s} - y _ {0}) ^ {2} + z _ {0} ^ {2}} \end{array}\tag{16}
$$

and the receiving-way slant-range history is 

$$
\begin{array}{c} R _ {R \_ i} (t _ {s}, n; \mathbf {P} _ {0}) = \| \mathbf {P} _ {R r \_ i, n} (t _ {s}) + \mathbf {P} _ {c \_ i} (t _ {s}) - \mathbf {P} _ {0} \| _ {2} \\ = \sqrt {\left(x ^ {\prime} {} _ {R , n} - x _ {0}\right) ^ {2} + (V t _ {s} - y _ {0}) ^ {2} + z _ {0} ^ {2}}. \end{array}\tag{17}
$$

Thus, the two-way slant-range error is 

$$
\Delta R _ {n _ {s}, n _ {m}; \mathbf {P} _ {0}} = R (n _ {s}, n _ {m}; \mathbf {P} _ {0}) - R _ {i} (n _ {s}, n _ {m}; \mathbf {P} _ {0})\tag{18}
$$

where $n _ { s }$ and $n _ { m }$ are the sampling points along the motion dimension and array dimension, respectively. $n _ { m }$ is the index of the $n _ { m } \mathrm { t h }$ combination of the transmitting and receiving channels. 

Let the motion parameter vector containing array center trajectory deviations and attitude angles is 

$$
\Pi (n _ {s}) = \left[ \Delta x _ {c} (n _ {s}), \Delta y _ {c} (n _ {s}), \Delta z _ {c} (n _ {s}), \alpha (n _ {s}), \gamma (n _ {s}) \right] ^ {T}.\tag{19}
$$

Then, $\Delta R _ { n _ { s } , n _ { m } ; { \bf P } _ { 0 } }$ can be expanded to the first-order at the initial motion parameter, that is, 0, and expressed as 

$$
\Delta R _ {n _ {s}, n _ {m}; \mathbf {P} _ {0}} \approx \psi_ {n _ {s}, n _ {m}, P _ {0}} \cdot \Pi (n _ {s})\tag{20}
$$

where $\psi _ { n _ { s } , n _ { m } , P _ { 0 } }$ is the matrix containing the first-order coefficients as presented in detail in the Appendix. 

## C. Motion Error Analysis

First, the echoes in the range-frequency domain after the range compression are modeled as 

$$
\begin{array}{l} S (f _ {r}, t _ {s}, n _ {m}; \mathbf {P} _ {0}) = \operatorname{rect} \left(\frac {f _ {r}}{B _ {r}}\right) \operatorname{rect} \left(\frac {t _ {s}}{T _ {s}}\right) \\ \times \exp \left\{\frac {- j 2 \pi (f _ {c} + f _ {r})}{c} R (t _ {s}, n _ {m}; \mathbf {P} _ {0}) \right\} \end{array}\tag{21}
$$

where $f _ { c }$ is the center frequency, $f _ { r }$ is the frequency relative to the $f _ { c } ,$ , rect(.) denotes the rectangular function with unit duration, $T _ { s }$ is the aperture time of the motion dimension, and $c$ is the speed of light. As we can see, the two-way slant-range history is in the phase term. However, the ideal matching function used in the LA-MIMO SAR focus process is function is 

$$
\begin{array}{l} H (f _ {r}, t _ {s}, n _ {m}; \mathbf {P} _ {0}) \\ = \exp \left\{\frac {j 2 \pi (f _ {c} + f _ {r})}{c} \times R _ {\mathrm{comp}} (t _ {s}, n _ {m}; \mathbf {P} _ {0}) \right\} \end{array}\tag{22}
$$

where $R _ { \mathrm { c o m p } } = R _ { i }$ for the focusing with ideal motion before autofocusing. Thus, the mismatch for this point target is 

$$
\begin{array}{c} \varphi_ {\text { mismatch }} (f _ {r}, t _ {s}, n _ {m}; \mathbf {P} _ {0}) \\ = \Delta \varphi_ {R C M} (f _ {r}, t _ {s}, n _ {m}; \mathbf {P} _ {0}) + \Delta \varphi (t _ {s}, n _ {m}; \mathbf {P} _ {0}) \end{array}\tag{23}
$$

where $\Delta \varphi _ { R C M } ( f _ { r } , t _ { s } , n _ { m } ; { \bf P } _ { 0 } )$ is the phase term of the range cell migration (RCM) error as 

$$
\Delta \varphi_ {R C M} (f _ {r}, t _ {s}, n _ {m}; \mathbf {P} _ {0}) = - \frac {2 \pi f _ {r}}{c} \times \Delta R _ {n _ {s}, n _ {m}; \mathbf {P} _ {0}}\tag{24}
$$

and $\Delta \varphi ( t _ { s } , n _ { m } ; \mathbf { P } _ { 0 } )$ is the phase error along the array and motion dimensions as 

$$
\Delta \varphi (t _ {s}, n _ {m}; \mathbf {P} _ {0}) = - \frac {2 \pi f _ {c}}{c} \times \Delta R _ {n _ {s}, n _ {m}; \mathbf {P} _ {0}}.\tag{25}
$$

The phase term of the RCM error will cause the RCM error in the slant-range dimension and the RCM error cannot be ignored if the RCM error is larger than half of one range sampling cell. And the phase error will cause the defocus along the motion and the array dimensions if the phase error is large. 

Then, the influence of every parameter in $\Pi ( n _ { s } )$ on phase error $\Delta \varphi$ is shown in Fig. 5(a)–(e). The system parameters in the analysis are listed in Table II. The phase errors of one point target $P _ { A }$ with the coordinate (51, 51, and 131.522 m) in AMCS are calculated and the value of parameters added in this calculation are shown in Fig. 6. As we can see in Fig. 5(a)–(e), all five motion parameters of the array in $\Pi ( n _ { s } )$ cause the phase error. And the phase errors of LA-MIMO SAR are not only variant along the motion dimension, but also variant along the array dimension. 

Other three point targets $P _ { B } , \ P _ { C }$ , and $P _ { D }$ are set to show the 3-D space-variant characteristic of the phase errors. Points $P _ { A } , P _ { B } \ ( 0 , 5 1$ , and 141.064 m), and $P _ { C } \ ( 5 1 , 0 ,$ and 141.064 m) have the same central-slant-range $r .$ Points $P _ { A }$ and $P _ { B }$ have the same squint angle of the motion dimension $\vartheta _ { s }$ and the different squint angles of the array dimension $\vartheta _ { m } .$ , which means that $P _ { A }$ and $P _ { B }$ are layover in the 2-D image of range and array dimensions. Points $P _ { A }$ and $P _ { C }$ have the same $\vartheta _ { m }$ and different $\vartheta _ { s }$ , which means that $P _ { A }$ and $P _ { C }$ are layover in the 2-D image of range and motion dimensions. Point $P _ { D } \ ( 2 7 . 2 ,$ 27.2, and 70.145 m) has the same $\vartheta _ { s }$ and $\vartheta _ { m }$ as point $P _ { A }$ and has the different central-slant-range r as point $P _ { A }$ . The phase error differences between points $P _ { A } , P _ { B } , P _ { C }$ , and $P _ { D }$ are shown in Fig. 5(f)–(h), which correspond to the space-variant characteristics along the motion direction, the array direction, and the slant-range direction, respectively. As we can see, the phase error has 3-D space-variant characteristic. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/9450557e75217a9e5da3024bcea48b29dfc36e272d74db8e1a394b2ddfb18b16.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/3c4cb685f3ea63568bdc40b74766cd00f7636267f514a42042661c1dcbbb43b6.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/50d7d80eb7f7d9669eed5a43417a0986d60ffd8188f75f0d6b309ea9075b46cb.jpg)



(b)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/5b77cc3b544105d79956d44a4195230a4f64f4c606d3d20d7e7d8ce6202d75e4.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/7345b35a0802b790f4a29650e609f5037c79bcf43ae69cc8861fef502847c50f.jpg)



(d)



(e)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/b7034db1df07338ee51fc990ed823300a2d980f0ec6c079b353cfddac2f3301f.jpg)



(c)



(f)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/6e342c60a3d19b0b3cae08227d28cd413e4bbbc058976aa8a9a1c962a5406778.jpg)



(g)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/4b07df6c8c9533dfc742716cb6cfd6ea6c7b7589bf15f48f77fd4dfe1e9eb118.jpg)



(h)



Fig. 5. Phase errors of point $P _ { A }$ caused by (a) x (n ), (b) $\Delta y _ { c } ( n _ { s } )$ , (c) $\Delta z _ { c } ( n _ { s } )$ , (d) α(n ), and (e) $\gamma \left( n _ { s } \right)$ . Phase error differences (f) between point $P _ { A }$ and point $P _ { B } ,$ (g) between point $P _ { A }$ and point $P _ { C } ,$ and (h) between point $P _ { A }$ and point $P _ { D }$


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/d75e818c688c470ca9099eadbe349b797f7f954a6ef6715c92eb5a0150f7f479.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/047a0374e183b51fb3a9f9248753ea25c5e378a4ec0a726842ee28dd73ca83a1.jpg)



(b)



Fig. 6. True values of time-variant motion parameters added in the analysis and simulation. (a) Three-dimensional trajectory deviations of the array center. (b) Yaw angle and roll angle of the array.


According to the above analysis, two conclusions can be obtained as follows. 

1) All of the five parameters in $\Pi ( n _ { s } )$ lead to the slant-range errors. The slant-range errors cause the 2-D phase errors along the slow time and the channels and may also cause the RCM errors. 

2) The error transfer matrix $\psi _ { n _ { s } , n _ { m } , P _ { 0 } }$ is relative to the 3-D coordinate of the target. In other words, the unknown motion parameters $\Pi ( n _ { s } )$ cause the serious 3-D-space-variant slant-range errors (SVSREs) in the wide beam. The 3-D SVSRE cause the 3-D-space-variant 2-D phase errors along the slow time and the channels. 

## III. AUTOFOCUS APPROACH FOR LA-MIMO SAR TOMOGRAPHY

In this section, the proposed autofocus approach for LA-MIMO SAR tomography is introduced. The main idea is to solve the problem of 3-D SVME by directly estimating the motion parameters discussed in Section II based on 3-D images. 3-D FFBP is performed for the whole scene imaging, and 3-D SPECAN algorithm is performed for the fast local imaging. The contrast optimization autofocus method is used to estimate the local 2-D phase errors. The whole flowchart of the proposed method is shown in Fig. 7, and the details of the important steps are as follows. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/4d0ae109bacd501345104fd814d943817c4a1710f140285a2182964edfe5e353.jpg)



Fig. 7. Flowchart of the proposed approach.


## A. 3-D FFBP

The 3-D FFBP is performed to obtain the whole scene 3-D images. 3-D FFBP is based on 3-D BP and faster than it and suitable for wide beam and complex trajectory. In order to make the number of imaging grids as small as possible, under the premise of satisfying Nyquist sampling, it is better to select the QPCG with a space-invariant 3-D resolution, which is the P : (r, cos $\vartheta _ { s } ,$ cos $\vartheta _ { m } )$ grid. The 3-D imaging process using the 3-D BPA is 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/3507096d8c93c36e7d5df91b9842ae30eb4d17cf7b0e642843f32068d05c79fd.jpg)



Fig. 8. Three-dimensional fast factorized back-projection procedures.


$$
\begin{array}{l} i (r, \cos \vartheta_ {s}, \cos \vartheta_ {m}; \mathbf {P} _ {0}) \\ = \int_ {B _ {r}} \int_ {T _ {s}} \sum_ {n _ {m}} S (f _ {r}, t _ {s}, n _ {m}; \mathbf {P} _ {0}) \times H (f _ {r}, t _ {s}, n _ {m}; \mathbf {P}) d t _ {s} d f _ {r} \end{array}\tag{26}
$$

where $R _ { \mathrm { c o m p } }$ in H is the slant-range compensated in the backprojection. For the first imaging with ideal motion, $R _ { \mathrm { { c o m p } } } =$ $R _ { i }$ . And for the finely imaging after motion parameters estimation, $R _ { \mathrm { c o m p } } \ = \ \hat { R }$ , where R<sup>ˆ</sup> is the two-way slant-range calculated by the estimated motion parameters. 

To reduce the amount of computation of 3-D BP, based on the 2-D FFBP [25], 3-D FFBP algorithm is proposed to accelerate the focusing process, as shown in Fig. 8. The 3-D local QPCG with low-resolution and sub-aperture BP are used for sub-aperture imaging. And the step-by-step fusion is performed by 3-D resampling to obtain the full-resolution 3-D image. The three dimensions of the local QPCG are $r _ { \mathrm { s u b } }$ (the slant range from the sub-aperture center), cos $\vartheta _ { m }$ , and cos $\vartheta _ { s }$ , respectively. And the grid spacing of kth stage is set according to 

$$
\Delta^ {(k)} (\cos \vartheta_ {s}) \leq \frac {\lambda_ {\min}}{2 L _ {s} ^ {(k)}}\tag{27}
$$

$$
\Delta^ {(k)} (\cos \vartheta_ {m}) \leq \frac {\lambda_ {\mathrm{min}}}{2 L _ {m} ^ {(k)}}\tag{28}
$$

where $\lambda _ { \operatorname* { m i n } }$ is the minimum wavelength of the wideband signal. $L _ { s } ^ { ( k ) }$ and $L _ { m } ^ { ( k ) }$ are the sub-aperture length of the motion/SAR dimension and array/MIMO dimension in the kth stage, respectively. They are shorter than the full-aperture length, change with the fusion stages, and finally, are equal to the full-aperture length in the last fusion stage. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/8eef4c353fd094eb1291fda49230c3cdb3cd51ae539c1ad9faeff7ff161f5a14.jpg)



Fig. 9. Diagram of local area selection.


## B. Local Motion Error Estimation

Local motion errors are estimated by local SPECAN 3-D imaging and contrast optimization local autofocusing after selecting local areas. In addition, the position is estimated by the time-correlation and the 2-D local phase errors should be unwrapped to obtain the 2-D local slant-range errors. The details are as follows. 

1) Local Area Selection: To ensure the accuracy of local autofocus, the high signal-to-clutter-ratio (SCR) local areas should be selected. Because the defocusing is mainly along the motion and channel dimensions in the QPCG, the 3-D local area selection can be divided into 1-D range selection and 2-D SCR selection. First, the high power range cells in the coarse image should be selected. And then, 2-D sliding windows should be performed to calculate the SCR along the motion and channel dimensions, as shown in Fig. 9. 

After that, the local areas with the highest SCRs included in the selected range cells are selected one by one. The protection units should be set to ensure the selected areas as scattered as possible. Then, the centers of the qth selected areas ${ \mathbf { P } } _ { q }$ should be coarsely recorded and can be converted to the coordinates in AMCS as $\mathbf { P } _ { c \_ q } = [ x _ { c \_ q } , y _ { c \_ q } , z _ { c \_ q } ] ^ { T }$ according to (11). Because of the defocusing, the coordinate $\mathbf { P } _ { c _ { - } q }$ is not accuracy and should be estimated again in the following steps. 

2) Local SPECAN 3-D Imaging: SPECAN is a fast imaging algorithm, but it cannot be used in the wide beam imaging because of the serious space-variant Doppler parameters [26]. However, it can be used in the focus of small local images. The main reason for choosing SPECAN 3-D imaging to obtain the local 3-D images is that the 2-D wavenumber spectrum of the SPECAN 3-D image along the motion and array dimensions directly corresponds to the motion and array dimension sampling points. Thus, the support intervals of the motion errors are space-invariant in the SPECAN 3-D image. The SPECAN 3-D imaging processing is as follows: 

$$
\begin{array}{l} i _ {\text { Local }} \big (r, \cos \vartheta_ {s}, \cos \vartheta_ {m}; \mathbf {P} _ {q} \big) \\ = \mathcal {F} _ {n _ {m}} \big \{\mathcal {F} _ {t _ {s}} \big \{\mathcal {F} _ {f _ {r}} ^ {- 1} \big \{S \big (f _ {r}, t _ {s}, n _ {m}; \mathbf {P} _ {q} \big) \\ \times H _ {\text { deramp }} \big (f _ {r}, t _ {s}, n _ {m}; \mathbf {P} _ {q} \big) \big \} \big \} \big \} \end{array}\tag{29}
$$

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/34c24cc70e8eca8cbe91e3082230d09ea873960ebeb928dbebced295b0a68df2.jpg)



Fig. 10. Example of the local position estimation.


where $\mathcal { F }$ and ${ \mathcal { F } } ^ { - 1 }$ mean the Fourier transform and inverse Fourier transform, respectively, which can be realized by the fast Fourier transform (FFT) algorithm. Before the Fourier transform, the echoes are arranged in the order of the virtual transmitting and receiving equivalent center positions $x _ { n _ { m } } ^ { \prime }$ along the channel dimension, and $x _ { n _ { m } } ^ { \prime } ( m , n ) =$ $( x ^ { \prime } _ { T , m } + { x ^ { \prime } } _ { R , n } ) / 2$ . The deramping function is 

$$
\begin{array}{l} H _ {\text { deramp }} \big (f _ {r}, t _ {s}, n _ {m}; \mathbf {P} _ {c \_ q} \big) \\ = \exp \bigg \{\frac {j 2 \pi \left(f _ {c} + f _ {r}\right)}{c} \times R _ {\text { comp }} \big (t _ {s}, n _ {m}; \mathbf {P} _ {c \_ q} \big) \bigg \}. \end{array}\tag{30}
$$

After SPECAN, the range units of the local images should be selected and the 2-D windows should be added along the motion dimension and channel dimension to select the local images. 

3) Local Position Estimation by Time-Correlation: The local positions of the local areas should be estimated from the defocused local 3-D images. Because of the defocusing of the local images, the recorded centers of them are not the accuracy centroid of them. Thus, the estimation of the local positions is necessary. Time correlations [27] along the three dimensions are performed, respectively, to estimate the more accuracy coordinates $\hat { { \bf P } } _ { q } ~ = ~ { \bf P } _ { f _ { - } q } ~ =$ $[ r _ { f \_ q } , \cos \vartheta _ { s _ { f \_ q } } , \cos \vartheta _ { m _ { f \_ q } } ] ^ { T }$ as (31)–(33), as shown at the bottom of the page, where $I _ { \mathrm { L o c a l } } ( n _ { r } , n _ { s } , n _ { m } ; q )$ is the local SPECAN image before range-IFFT and 2-D FFT. $n _ { r }$ is the index in the range direction. $\Delta x _ { n _ { m } } ^ { \prime }$ is the interval of $x _ { n _ { m } } ^ { \prime } . \stackrel { } { }$ ∗ means the conjugate operation. 

A comparison of the local position estimation results processed by different strategies is shown in Fig. 10. As we can see, the local image is severely defocused. When the maximum amplitude pixel or the maximum SCR pixel of the local 3-D image is selected as the position of the local area, the position estimation results have large errors and will cause the large error of the motion error parameter estimation later, mainly because the local image is defocused. The time-correlation method can estimate the local area position more accurately even if the local image is defocused. 

Then, the SPECAN should be performed again according to the updated coordinates to make sure the accuracy of the SPECAN process. 

4) Local Phase Error Estimation: The local phase errors of the local areas are approximately space-invariant and can be estimated by the maximum contrast optimization. Assuming the phase error of the qth selected local area is $\Delta \varphi ( n _ { s } , n _ { m } ; q )$ then the local image after phase error compensation is 

$$
\begin{array}{c} \chi (n _ {r}, n _ {s}, n _ {m}; q) = \mathcal {F} _ {n _ {m}} \big \{\mathcal {F} _ {n _ {s}} \big \{I _ {\text { deramp }} (n _ {r}, n _ {s}, n _ {m}; q) \\ \times \exp [ - j \Delta \varphi (n _ {s}, n _ {m}; q) ] \} \big \} \end{array}\tag{34}
$$

where $I _ { \mathrm { d e r a m p } } ( n _ { r } , n _ { s } , n _ { m } ; q )$ is the echo of the local image after 2-D deramping. 

The image contrast of the local image is 

$$
C = \sqrt {\frac {E \left[ \chi_ {k} ^ {4} \right]}{E \left[ \chi_ {k} ^ {2} \right] ^ {2}} - 1} = \sqrt {K \frac {\sum_ {k = 1} ^ {K} | \chi_ {k} | ^ {4}}{\left[ \sum_ {k = 1} ^ {K} | \chi_ {k} | ^ {2} \right] ^ {2}} - 1}\tag{35}
$$

where K is the pixel number of the local image and k is the index after arranging the pixels of the 3-D local image into a 1-D sequence. 

According to energy conservation theorem, $\textstyle \sum _ { k = 1 } ^ { K } | \chi _ { k } | ^ { 2 }$ is constant whatever the compensated phase errors are. Therefore, the local image contrast can be simplified as $C _ { e q } \ =$ $\textstyle \sum _ { k = 1 } ^ { K } | \chi _ { k } | ^ { 4 }$ 

Then, monotone cyclic optimization [28], [29] is applied to estimate the phase error. And the complex error term $\hat { s } _ { e } ( n _ { s } , n _ { m } ; q )$ with the estimated phase error $\Delta \hat { \varphi } ( n _ { s } , n _ { m } ; q )$ as the phase can be obtained by 

$$
\hat {s} _ {e} (n _ {s}, n _ {m}; q) = \exp \{j \Delta \hat {\varphi} (n _ {s}, n _ {m}; q) \} = \frac {Y}{| Y |}\tag{36}
$$

where 

$$
\begin{array}{l} Y = \sum_ {n _ {r} = 1} ^ {N _ {r}} I _ {\text { curr }} ^ {*} (n _ {r}, n _ {s}, n _ {m}; q) \\ \quad \times \mathcal {F} _ {n _ {m}} ^ {- 1} \big \{\mathcal {F} _ {n _ {s}} ^ {- 1} \big \{| \chi (n _ {r}, n _ {s}, n _ {m}; q) | ^ {2} \\ \quad \times \chi (n _ {r}, n _ {s}, n _ {m}; q) \} \big \}. \end{array}\tag{37}
$$

$$
r _ {f _ {-} q} = r _ {c _ {-} q} + \frac {c}{4 \pi \left(f _ {s} / N _ {r}\right)} \arg \left\{\sum_ {n _ {m} = 1} ^ {N _ {m}} \sum_ {n _ {s} = 1} ^ {N _ {s}} \sum_ {n _ {r} = 2} ^ {N _ {r}} I _ {\text { Local }} (n _ {r}, n _ {s}, n _ {m}; q) \cdot I _ {\text { Local }} ^ {*} (n _ {r} - 1, n _ {s}, n _ {m}; q) \right\}\tag{31}
$$

$$
\cos \vartheta_ {s _ {f - q}} = \cos \vartheta_ {s _ {c - q}} + \frac {\lambda}{4 \pi \cdot V \cdot P R F} \arg \left\{\sum_ {n _ {m} = 1} ^ {N _ {m}} \sum_ {n _ {s} = 2} ^ {N _ {s}} \sum_ {n _ {r} = 1} ^ {N _ {r}} I _ {\text { Local }} (n _ {r}, n _ {s}, n _ {m}; q) \cdot I _ {\text { Local }} ^ {*} (n _ {r}, n _ {s} - 1, n _ {m}; q) \right\}\tag{32}
$$

$$
\cos \vartheta_ {m _ {f _ {-} q}} = \cos \vartheta_ {m _ {c _ {-} q}} + \frac {\lambda}{4 \pi \cdot \Delta x ^ {\prime} {} _ {n _ {m}}} \arg \left\{\sum_ {n _ {m} = 2} ^ {N _ {m}} \sum_ {n _ {s} = 1} ^ {N _ {s}} \sum_ {n _ {r} = 1} ^ {N _ {r}} I _ {\text { Local }} (n _ {r}, n _ {s}, n _ {m}; q) \cdot I _ {\text { Local }} ^ {*} (n _ {r}, n _ {s}, n _ {m} - 1; q) \right\}\tag{33}
$$

The estimation and compensation step can be iterative, which means that when the estimation result is obtained, the compensation is conducted subsequently. $I _ { \mathrm { c u r r } } ( n _ { r } , n _ { s } , n _ { m } ; q )$ is the current deramped echo after the phase error compensation using the last estimated phase error. The local image contrast will improve as the estimation and compensation step goes on, when the variation of image contrast is lower than a threshold, the iteration will stop. 

It should be noted that the local phase error estimation is used to estimate the 2-D phase errors, and the RCM errors are ignored. If the motion errors are large, the RCM errors may exist and may be larger than half of one slant-range cell. In this case, the downsampling can be performed before local SPECAN 3-D imaging to make the RCM errors less than half of one slant-range cell, and then, the RCM errors can be ignored. 

5) Local Slant-Range Error Calculation: Local slant-range errors are obtained from local phase errors mainly based on 2-D phase unwrapping. After the local phase error estimation, the wrapped phase error can be obtained from $\hat { s } _ { e } ( n _ { s } , n _ { m } ; q )$ However, the unwrapped phase error should be obtained to calculate the local slant-range error. Thus, the 2-D phase error should be unwrapped. Fortunately, the positions of the equivalent elements corresponding to the sampled data of the array dimension are dense enough in our LA-MIMO radar system, and the motion of the array has inertia, so the phase gradient of the phase error will not jump greatly. Thus, the phase gradient can be used to obtain the unwrapped phase error. 

The phase gradient can be obtained by the conjugate multiplication of the adjacent estimation results as 

$$
\begin{array}{l} \hat {\varphi} _ {g _ {- 1}} (n _ {s}, n _ {m}; q) \\ \quad = \arg \bigl \{\hat {s} _ {e} (n _ {s}, n _ {m}; q) \times \hat {s} _ {e} ^ {*} (n _ {s} - 1, n _ {m}; q) \bigr \} \\ \quad \times \hat {\varphi} _ {g _ {- 2}} (n _ {s}, n _ {m}; q) \\ \quad = \arg \bigl \{\hat {s} _ {e} (n _ {s}, n _ {m}; q) \times \hat {s} _ {e} ^ {*} (n _ {s}, n _ {m} - 1; q) \bigr \} \end{array}\tag{38}
$$

(39) 

and then the accumulation can be performed to obtain the unwrapped phase errors $\Delta \hat { \varphi } ( n _ { s } , n _ { m } ; q )$ as 

$$
\begin{array}{l} \Delta \hat {\varphi} (n _ {s}, n _ {m}; q) = \arg \{\hat {s} _ {e} (1, 1; q) \} \\ \qquad + \sum_ {p = 1} ^ {n _ {m} - 1} \hat {\varphi} _ {g _ {- 2}} (1, p; q) + \sum_ {k = 1} ^ {n _ {s} - 1} \hat {\varphi} _ {g _ {- 1}} (k, n _ {m}; q). \end{array}\tag{40}
$$

Fig. 11 shows one local 2-D phase error of point $P _ { C }$ in Section II-C. Fig. 11(a) is the phase error before unwrapping and Fig. 11(b) is the phase error after unwrapping. As we can see, the unwrapped phase can be used to calculate the local slant-range error. 

After that, the low-pass filter can be performed to reduce the phase noise of the estimated phase error. Finally, the estimated local 2-D slant-range error can be calculated from phase error as 

$$
\Delta \hat {R} _ {n _ {s}, n _ {m}, q} = - \frac {\lambda}{2 \pi} \Delta \hat {\varphi} (n _ {s}, n _ {m}; q).\tag{41}
$$

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/b978974c47ceb1d71f57a41a216874b032da2f2a86a589895f439e19126c2247.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/45c3c610bb2a12791fad9518707aced885053900f845b02ec73ad3b0cf67f7d4.jpg)



(a)



(b)



Fig. 11. Phase error of point $P _ { C }$ in Section II-C (a) before unwrapping and (b) after unwrapping.


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/90397547edf9639555afd3303c4093120e1fcc38314bda0522d1171f20e14919.jpg)



Fig. 12. Coordinate of the point target array set in simulation.


## C. Time-Variant Motion Error Parameter Estimation

The instantaneous motion error parameters including the time-variant 3-D trajectory deviations of the array center and the time-variant attitude angles of the array are estimated based on the local slant-range errors and the local positions of the several local areas. According to (20), the motion parameter estimation problem can be expressed by matrices as 

$$
\hat {\Pi} (n _ {s}) = \underset {\Pi} {\arg \min} \left\{\| \Omega (n _ {s}) - \Phi_ {\text { all }} \cdot \hat {\Pi} (n _ {s}) \| ^ {2} \right\}\tag{42}
$$

where $\Phi _ { \mathrm { a l l } }$ is detailed in the Appendix. And $\Omega ( n _ { s } )$ is the local slant-range errors and detailed in the Appendix. 

This problem can be estimated by the WLSE as 

$$
\hat {\Pi} (n _ {s}) = \left(\Phi_ {\mathrm{all}} ^ {\mathbf {T}} \mathbf {W} ^ {- 1} \Phi_ {\mathrm{all}}\right) ^ {- 1} \cdot \Phi_ {\mathrm{all}} ^ {\mathbf {T}} \mathbf {W} ^ {- 1} \Omega (n _ {s})\tag{43}
$$

where W is the weighted coefficient matrix calculated as 

$$
\mathbf {W} = \left[ \begin{array}{c c c c} \mathbf {w} _ {1} & \mathbf {0} & \dots & \mathbf {0} \\ \mathbf {0} & \mathbf {w} _ {2} & \dots & \mathbf {0} \\ \vdots & \vdots & \ddots & \vdots \\ \mathbf {0} & \mathbf {0} & \dots & \mathbf {w} _ {N _ {m}} \end{array} \right]\tag{44}
$$

where $\mathbf { w } _ { 1 } = \mathbf { w } _ { 2 } = \cdot \cdot \cdot = \mathbf { w } _ { N _ { m } } = \mathrm { d i a g } \{ { \sigma _ { 1 } } ^ { 2 } , { \sigma _ { 2 } } ^ { 2 } , \dots , { \sigma _ { Q } } ^ { 2 } \}$ and ${ \sigma _ { q } } ^ { 2 }$ is the variance of the gradient of the qth local slant-range error. 

In order to reduce the amount of computation, several sampling points of the channel dimension can be chosen to calculate the WLSE rather than the all sampling points. 

Then, the coordinates of APCs of all channels in AMCS can be calculated according to (1)–(6) using the updated motion parameters, and the fine imaging can be performed to obtain the well-focused 3-D image. The iteration can be performed to further improve imaging quality and obtain the more accuracy estimated motion parameters. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/f330eb710ccd6b91473b0598772bda3b1bd29db349d22218d2ff0f406c42426d.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/9d736d722b70476a14f570a1b60217edb9748bf175e466b0b2b56f1c9036362d.jpg)



(b)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/65aca57012f4cadcba0d2f0aa7707fc6cee8e7454851e1905abeaa4a6a3e7424.jpg)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/36653e87b4662653f60b9c208cb9aaeb10a0c603c9d4da7a526e2966d492709b.jpg)



(d)



Fig. 13. Gray images of the simulation data 3-D FFBP imaging results observed and accumulated along the slant-range direction (colored by the normalized amplitude) processed by (a) ideal track, (b) 3-D minimum entropy autofocusing, (c) TDE based on 2-D imaging, and (d) proposed autofocus approach.


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/eacee4f60ba6a07a7ea7d4154ee732df7fc347683ce920cd10e11d5e3cf9c830.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/1539042c62e719779ffde95e19d794f669f6ed04b769a3733f96a80bda12c62b.jpg)



(b)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/ebfa3cc07ee6a6880af6d49dc63e91e0c7a0efa2045a98cf6a75ab3c2a3ff45e.jpg)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/de787b37107a76b81591d60cc10e520a550687ee568a9114829d2822b3b1bc0b.jpg)



(d)



Fig. 14. Point clouds of the 3-D imaging results in simulation processed by (a) ideal track, (b) 3-D minimum entropy autofocusing, (c) TDE based on 2-D imaging, and (d) proposed autofocus approach.


## IV. EXPERIMENTAL RESULTS

## A. Simulation

One UGV LA-MIMO SAR autofocus simulation experiment with unknown track and attitude angles is shown in this section. The simulation parameters are listed in Table II. The unknown track deviation set by integrating a random time-variant 3-D acceleration and the unknown yaw and roll angles are all shown in Fig. 6. A point target array is set in the scene, as shown in Fig. 12. 

The processing results for imaging without autofocusing and three autofocus approaches are shown to verify the effectiveness of the proposed approach. The first approach is 3-D minimum entropy autofocusing in [21]. This approach can estimate the space-invariant 2-D phase errors of the 3-D images. The second is the trajectory deviation estimation (TDE) method based on 2-D imaging in [30] and 3-D FFBP imaging using the estimated trajectory. This method assumes that all scattering points are in a 2-D plane and cannot estimate the attitude angles. The third is the proposed autofocus approach for LA-MIMO SAR 3-D imaging. 

After obtaining the 3-D image matrix, some visualization operations are performed to demonstrate and compare the 3-D imaging results. 

First, the gray images of the simulation data 3-D imaging results observed and accumulated along the slant-range direction are shown in Fig. 13, because the 3-D imaging results of the comparison approaches are mainly defocusing along the array and velocity direction. As we can see, the comparison images are severely defocused. Meanwhile, the image processed by the proposed approach is well focused. 

Then, the point clouds of the 3-D imaging results are compared in Fig. 14, obtained by the fixed amplitude threshold detection. As we can see, the point cloud autofocused by the proposed approach is well focused and have more accuracy positions. In addition, the 3-D responses of points A–C marked in Fig. 12 are shown in Fig. 15. It is obvious that the results processed by the proposed approach have the best focusing quality, which further proves the applicability of the proposed method to 3-D SVMEs. 

Fig. 16 shows the results of the motion parameter estimation. Fig. 16(a) and (d) are the estimation results and estimation errors of the 3-D track errors processed by TDE based on 2-D imaging, respectively. As we can see, the estimation errors are too large to focus the image well. Fig. 16(b) and (e) are the estimation results and estimation errors of the 3-D track errors of the array center processed by the proposed approach, respectively, and Fig. 16(c) and (f) are the estimation results and estimation errors of the attitude angles of the array processed by the proposed approach, respectively. As we can see, the residual estimation errors of the track and attitude angles are small and the residual phase error caused by this residual estimation error is less than π/4 rad and can be ignored. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/4ad1eb506a6b9e76dc4643329081a1a72f4ee7e9a63e258a7bd3c5c13be9f858.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/bd453d16830857d63b5cd1d96c87ef852277f121ab2b3a063ea0f3568aba4d3f.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/9d8b2486cd29b281d917350484a14c4273a57add74132f52ddb585415e6af8c0.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/8367473629fb1cda48fd552fb46d8817e6dccc313bff7b0350a59c79226f55b1.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/16083aaa4c56ee188304f65898a7a2e7bc5d8a3149fe54482f59195d5ffae612.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/90fdfc0148408f9d9654d9e7773feac33cfbd72aca6f89984bee20dda10784e2.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/9af0e7d26a8cf26f01f18b6b15b2f8bde9885b21d545551487891036693b26c1.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/c6578ad5bff781e5e00401aec9bf50782aed77b9f71139912a2a994c50dc041a.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/6e2d1c847eca73c588bd1fd2a5de66da624ea2057eb109a063ef13a89d12b19a.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/376789f3bf9f7aea0f9061c0bc9080e6bef71cf33bdef5985bdfaa7cbb9e7cb2.jpg)



(b)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/d2d096c64be304f68da89377be869567b4ffe717b228ea4628e3822aae68ac05.jpg)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/03a7308b91f4e9a76f7a684bb19dd0cabe3bdc07325cd2877fd14d3737039c5d.jpg)



(d)



Fig. 15. Three-dimensional response of points A–C in the simulation imaging processed by (a) ideal track, (b) 3-D minimum entropy autofocusing, (c) TDE based on 2-D imaging, and (d) proposed autofocus approach.


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/e39df5600bb571f848c4142b3ae3c383d823a2ca0a6b7348d40249b2d2b8e79e.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/06e0743774005d7a455cce53b3d8f5f1b6b8678f9aca1635954575584337a742.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/d2f8871c6a934ae75077cc57005fa286fa4d7e275e13f3713076801fd215de09.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/00054bebaa4096d835c4a9258cd4fb9fdd16c6d28525bfaedfd2b8df84d8d206.jpg)



(b)



(d)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/20fdc7f9b68279a1cfd531aab8b71345270d473d6a1dc306dd0f173edba32f76.jpg)



(e)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/21f8b043f4dbcceb48fc13ca49c03c2c608fc808edb93e5f08285ba7fcbee9c8.jpg)



(f)



Fig. 16. Results of motion error estimation in the simulation. (a) and (d) Estimation results and estimation errors of the 3-D track errors processed by TDE based on 2-D imaging, respectively. (b) and (e) Estimation results and estimation errors of the 3-D track errors of the array center processed by the proposed approach, respectively. (c) and (f) Estimation results and estimation errors of the attitude angles of the array processed by the proposed approach, respectively


## B. Real UGV LA-MIMO SAR Data Processing

1) UGV LA-MIMO SAR System: A Ku-band LA-MIMO radar is used in the UGV LA-MIMO SAR tomography experiment. The LA-MIMO radar has 16 transmitting channels and 16 receiving channels, as shown in Fig. 17. It transmits and receives the frequency-modulated continuous wave (FMCW) 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/3e7504f32413fe8978a733953df29c28dd96d987078b4a44ee48dbe0c25cb156.jpg)



Fig. 17. LA-MIMO radar applied in the experiment.


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/96e0b4d8d5e68f486a63ceed1de5773de750d1e531fc40cac260f6ff84381fc1.jpg)



Fig. 18. Geometry of the UGV LA-MIMO SAR tomographic imaging experiment.


signal and works in the time division multiplexing mode. The radar uses only one transmitting channel to transmit signal and all of the receiving channels to receive echoes at the same time. And it switches transmitting channels in the different time period. 

The LA-MIMO radar is vertically mounted on a crawler-type UGV moving on the ground, as shown in Fig. 18. 

The main parameters of the UGV LA-MIMO SAR system in the real data are basically the same as the parameters in Table II. The differences are that the beamwidth of the system in real data is 800 MHz and the length of the motion track is about 3.3 m. Due to the simple power transmission structure, manual control, and ground undulation, the UGV LA-MIMO radar has the curved track and the variant attitude. No IMU or INS is installed on the system. It should be noted that the channel-to-channel amplitude and phase errors (CAPEs) of the MIMO radar system have been calibrated by the CAPE estimation approach in [31], and the average velocity has been estimated by the traditional velocity estimation approach based on the map drift method [32]. However, because of the unknown complex track error and time-variant attitude angles, the UGV LA-MIMO SAR 3-D image before finely autofocusing is obviously defocused. 

2) Imaging Scene: The observation scene is mainly the western side of the Central Teaching Building of Beijing Institute of Technology (BIT), as shown in Fig. 18 (area surrounded by red border). In addition, the local amplification of the imaged building is shown in Fig. 19. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/e1fce520d7929edde3e9a900c325db723a6fdbb8b97dc869d17cb49adfbba1e9.jpg)



Fig. 19. Zoomed-in local of the imaged building.



TABLE III



ENTROPY OF 3-D IMAGE ACHIEVED BY DIFFERENT METHODS IN THE REAL DATA PROCESSING


<table><tr><td>Approach</td><td>Image entropy</td></tr><tr><td>Coarse 3-D FFBP without autofocus</td><td>14.3928</td></tr><tr><td>Minimum entropy 3-D autofocusing</td><td>14.1939</td></tr><tr><td>TDE based on 2-D imaging</td><td>13.4960</td></tr><tr><td>The proposed approach</td><td>12.9478</td></tr></table>

3) Processing Results: The processing approaches are consistent with those in the simulation. To clearly demonstrate the 3-D imaging results, the point clouds are obtained by the fixed amplitude threshold detection and the coordinates are converted to a coordinate system $O - X _ { c v } Y _ { v } U$ , where the U-axis is the sky direction, the $Y _ { \upsilon } { - } \mathrm { a x i s }$ is the velocity direction, and the $X _ { c v } \mathrm { - a x i s }$ is the cross-velocity direction, as shown in Fig. 18. The gray images observed along the array direction are shown in Fig. 20. The point clouds colored by the sky direction coordinates of the real data 3-D FFBP imaging results are demonstrated in Fig. 21 and the local amplifications of the area within the black dotted box of Fig. 21 are demonstrated in Fig. 22. As we can see, the compared results have obvious defocusing and the proposed approach can focus on the building well. In addition, the 3-D responses of the point A within the red circle of Fig. 20(a) are shown in Fig. 23. As we can see from Figs. 20 and 23, the compared results are defocus mainly along the motion direction. Meanwhile, the results autofocused by the proposed approach is well focused. The 2-D profiles in the cross-slant-range direction of points A and B marked in Fig. 20(a) are shown in Figs. 24 and 25, respectively, which also proves that the proposed approach has the best focusing effect. 

The 3-D image entropy is listed in Table III. As shown in Table III, the result processed by the proposed autofocus approach has the minimum entropy which means the focusing performance of the proposed approach is the best. 

Last, the focusing performance is evaluated. The resolution [impulse response width (IRW)], the peak-sidelobe 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/99706f836fae3be5920f80ae802f201b853552655e269b2831a2af92835a91da.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/a6438991129c3879a0e239aa7b1e334f3c7127abaabfb73ac602febaa5f3690e.jpg)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/b7f2cc004593dbd405c0fa1c3a7047680ff780e1ffbbc15d37fc9c492066fcd3.jpg)



(b)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/c0b694e5bc99220be82e918a05a9641b12f2cb7dbb23b1607a0b6fe072d3483d.jpg)



(d)



Fig. 20. Gray images of the real data 3-D FFBP imaging results observed and accumulated along the array direction processed by (a) ideal track, (b) 3-D minimum entropy autofocusing, (c) TDE based on 2-D imaging, and (d) proposed autofocus approach.


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/701609d1bf7e20d76eded0bcc6fff6603a68341deca9740b73966ba847970f52.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/63e38afbb7fde914fa397a3dbb13e78a9d57c73546a6f44bcd7d078efe6d2f0b.jpg)



(b)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/565168f73249fa5a78d1c9c8ef3eee7bdc88125a86cbad0a64ef43a93df7085f.jpg)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/d9b6da004a829ef5f7628dee46d907c9a64eafb671f0ae9912e13e1a841d289e.jpg)



(d)



Fig. 21. Point clouds (colored by the sky direction coordinates) of the real data 3-D FFBP imaging results processed by (a) ideal track, (b) 3-D minimum entropy autofocusing, (c) TDE based on 2-D imaging, and (d) proposed autofocus approach.


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/f06ef6d1080379eb4eaee0be76872120b20808ccb8db6ebe69a4ae46fcce78f2.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/68fd94dfc7176b174967865e028a3d26ca1ea9aeb1f6b95d5663c939a5b8445f.jpg)



(b)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/476c984c2ad49c5d6012c1e11d466abe66ff33936aa80b8b6edd9212618ab724.jpg)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/efb8299867d22dceebdcc6b0cfc5ffbad9d55b6eabc8446f8de7b2fd23234a27.jpg)



(d)



Fig. 22. Local amplifications of the point clouds in Fig. 21 (area within the black dotted box of Fig. 21) processed by (a) ideal track, (b) 3-D minimum entropy autofocusing, (c) TDE based on 2-D imaging, and (d) proposed autofocus approach.


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/ef75f16aef3d24a65a73a9190f2552ef67471c5ad07afb679bbf6adee8654ede.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/338d6085f37ac7b17c28d13c714ca479685f550a6c90f9553a5d3219069876ca.jpg)



(b)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/64b245a035495ba69740b8ffc1435f176a63cade42ea8a0dcb37b03b3aebebc5.jpg)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/47496616e5fd5e2e5221bdae5fa314ae6a57ba09bf22090647d6196175201b7c.jpg)



(d)



Fig. 23. Three-dimensional response of point A in real data imaging processed by (a) ideal track, (b) 3-D minimum entropy autofocusing, (c) TDE based on 2-D imaging, and (d) proposed autofocus approach.


ratio (PSLR), and the integrated-sidelobe ratio (ISLR) of the points A and B are shown in Tables IV and V, respectively. And the results of the proposed approach have the best focusing performance and the resolution is very close to the theoretical value. (In the real data, the theoretical resolution in the slant-range direction is about 0.25 m added by the hamming window, the theoretical resolution along the cos $\vartheta _ { s }$ is about 0.0025 and the theoretical resolution along the cos $\vartheta _ { m }$ is about 0.0070). 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/667977c162f71bd28b2b48918178beab8b2fe20086285586a69eca2005f55315.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/0d069da95b2a3bae051ec73ab3f496fc3903d5942d650c34324ac0db6535ebd5.jpg)



(b)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/7b8750723e7b45ad29450975de01ea59a29ae24f810b6f7d7f7be105fb6114a0.jpg)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/6111ab0870d8f7ee9f7c7f98fc68ce2544aed8ce1fd7f35d8779d51107c06f39.jpg)



(d)



Fig. 24. Two-dimensional profile of point A in the cross-slant-range direction in real data imaging processed by (a) ideal track, (b) 3-D minimum entropy autofocusing, (c) TDE based on 2-D imaging, and (d) proposed autofocus approach.


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/21e82bb8161131433372dfcaae3578734ecc7a1d8eb8dce432c4d3a06fc4438a.jpg)



(a)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/8ca8967c41718847b51c9156c0a1ce566170d0dd2c6bdc9c47f592d17b079bd3.jpg)



(b)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/bda5cdb11f1c3ee6f0967b9d1d3b94405c4a6f8101f56f8d0b2f37989d117c16.jpg)



(c)


![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/fb8e9919032d7816b457550323798c5d2e077fa9a2a016904a64b28442a6b193.jpg)



(d)



Fig. 25. Two-dimensional profile of point B in the cross-slant-range direction in real data imaging processed by (a) ideal track, (b) 3-D minimum entropy autofocusing, (c) TDE based on 2-D imaging, and (d) proposed autofocus approach.



TABLE IV



FOCUSING PERFORMANCE EVALUATION OF POINT A


<table><tr><td rowspan="2">Approach</td><td colspan="3">Slant-range direction (r)</td><td colspan="3">Motion direction (<eq>\cos \vartheta_s</eq>)</td><td colspan="3">Array direction (<eq>\cos \vartheta_m</eq>)</td></tr><tr><td>IRW</td><td>PSLR</td><td>ISLR</td><td>IRW</td><td>PSLR</td><td>ISLR</td><td>IRW</td><td>PSLR</td><td>ISLR</td></tr><tr><td>Coarse 3-D FFBP without autofocus</td><td>0.259m</td><td>-15.88dB</td><td>-16.52dB</td><td>0.00325</td><td>-3.68dB</td><td>-1.00dB</td><td>0.00754</td><td>-14.02dB</td><td>-11.25dB</td></tr><tr><td>Minimum entropy 3-D autofocusing</td><td>0.259m</td><td>-16.47dB</td><td>-16.73dB</td><td>0.00277</td><td>-3.24dB</td><td>-2.74dB</td><td>0.00754</td><td>-13.24dB</td><td>-9.29dB</td></tr><tr><td>TDE based on 2-D imaging</td><td>0.259m</td><td>-16.40dB</td><td>-16.92dB</td><td>0.00276</td><td>-12.51dB</td><td>-8.39dB</td><td>0.00754</td><td>-13.64dB</td><td>-11.01dB</td></tr><tr><td>The proposed approach</td><td>0.259m</td><td>-16.87dB</td><td>-17.48dB</td><td>0.00260</td><td>-12.48dB</td><td>-10.17dB</td><td>0.00754</td><td>-13.74dB</td><td>-11.25dB</td></tr></table>


TABLE V



FOCUSING PERFORMANCE EVALUATION OF POINT B


<table><tr><td rowspan="2">Approach</td><td colspan="3">Slant-range direction (r)</td><td colspan="3">Motion direction (<eq>\cos \vartheta_s</eq>)</td><td colspan="3">Array direction (<eq>\cos \vartheta_m</eq>)</td></tr><tr><td>IRW</td><td>PSLR</td><td>ISLR</td><td>IRW</td><td>PSLR</td><td>ISLR</td><td>IRW</td><td>PSLR</td><td>ISLR</td></tr><tr><td>Coarse 3-D FFBP without autofocus</td><td>0.233m</td><td>-13.67dB</td><td>-14.18dB</td><td>0.00342</td><td>-7.61dB</td><td>-3.90dB</td><td>0.00754</td><td>-11.50dB</td><td>-9.85dB</td></tr><tr><td>Minimum entropy 3-D autofocusing</td><td>0.233m</td><td>-15.43dB</td><td>-16.12dB</td><td>0.00277</td><td>-8.43dB</td><td>-8.18dB</td><td>0.00843</td><td>-11.93dB</td><td>-9.44dB</td></tr><tr><td>TDE based on 2-D imaging</td><td>0.233m</td><td>-14.09dB</td><td>-14.57dB</td><td>0.00277</td><td>-13.56dB</td><td>-9.06dB</td><td>0.00754</td><td>-11.61dB</td><td>-10.25dB</td></tr><tr><td>The proposed approach</td><td>0.233m</td><td>-14.47dB</td><td>-14.98dB</td><td>0.00260</td><td>-13.21dB</td><td>-10.49dB</td><td>0.00754</td><td>-11.62dB</td><td>-10.29dB</td></tr></table>

## C. Discussion

The proposed approach can also be used in the autofocus for UAV LA-MIMO SAR 3-D imaging. UAV also has the complex time-variant trajectory and attitude angles affected by atmospheric turbulence especially the small UAV. In addition, the proposed approach can also be used in the low band condition. 

The proposed approach can also be used in the far slant-range with the lower resolution along the array dimension, because the proposed approach does not rely on the high resolution. 

## V. CONCLUSION

This article proposed an autofocus approach for the LA-MIMO SAR tomography. It outperforms the existing autofocus method by being able to simultaneously correct the 3-D SVMEs caused by the wide beam and the time-variant motion errors led by the complex time-variant translational track and attitude angles of the LA-MIMO radar. 

Specifically, the motion error model of LA-MIMO SAR is first formed, described by the 3-D track errors of the array center and the two attitude angles. Afterward, an autofocus approach based on the motion parameter estimation is proposed. The approach mainly consists of 3-D FFBP imaging, multiple local autofocusing via local SPECAN 3-D focusing and the maximum contrast optimization 2-D local autofocus, and estimation of the time-variant motion parameters including translational track and attitude angles by the WLSE. The proposed approach can adapt the unknown complex 3-D track errors of the array center, the unknown time-variant attitude angles of the array, and the 3-D SVME caused by the wide beam of the LA-MIMO radar. Thus, it can obtain the well-focused 3-D images of the LA-MIMO SAR without high-precision IMU. 

Both the simulation and the real data experiments demonstrate the effectiveness of the approach. Specifically, a new UGV LA-MIMO SAR prototype system has been built to execute the tomography experiment, showing that the proposed approach outperforms the existing 2-D and 3-D autofocus approaches by contributing to the minimum image entropy. 

## APPENDIX

## DERIVATION OF MOTION ERROR MODEL

The coefficients $\psi _ { n _ { s } , n _ { m } , P _ { 0 } }$ of the first-order expansion of the slant-range error R in (20) is detailed as 

$$
\begin{array}{c} \psi_ {n _ {s}, n _ {m}, P _ {0}} = \left[ \psi_ {x \_ n _ {s}, n _ {m}, P _ {0}}, \psi_ {y \_ n _ {s}, n _ {m}, P _ {0}}, \psi_ {z \_ n _ {s}, n _ {m}, P _ {0}} \right. \\ \left. \psi_ {\alpha \_ n _ {s}, n _ {m}, P _ {0}}, \psi_ {\gamma \_ n _ {s}, n _ {m}, P _ {0}} \right] | _ {\Pi = \Pi_ {\text {cur}}} \end{array}\tag{A.1}
$$

where $\Pi _ { \mathrm { c u r r } }$ is the current motion parameters, which means that $\Pi _ { \mathrm { c u r r } } = \mathbf { 0 }$ before the first motion parameter estimation and $\Pi _ { \mathrm { c u r r } }$ is equal to the last estimated motion parameters after the first estimation. The coefficients are detailed as 

$$
\psi_ {x \_ n _ {s}, n _ {m}, P _ {0}} = \frac {\xi_ {x , T , m} (n _ {s})}{R _ {T} (n _ {s} , m ; \mathbf {P} _ {0})} + \frac {\xi_ {x , R , n} (n _ {s})}{R _ {R} (n _ {s} , n ; \mathbf {P} _ {0})}
$$

$$
\psi_ {y _ {-} n _ {s}, n _ {m}, P _ {0}} = \frac {\xi_ {y , T , m} (n _ {s})}{R _ {T} (n _ {s} , m ; \mathbf {P} _ {0})} + \frac {\xi_ {y , R , n} (n _ {s})}{R _ {R} (n _ {s} , n ; \mathbf {P} _ {0})}
$$

$$
\psi_ {z _ {-} n _ {s}, n _ {m}, P _ {0}} = \frac {\xi_ {z , T , m} (n _ {s})}{R _ {T} (n _ {s} , m ; \mathbf {P} _ {0})} + \frac {\xi_ {z , R , n} (n _ {s})}{R _ {R} (n _ {s} , n ; \mathbf {P} _ {0})}
$$

$$
\begin{array}{l} \psi_ {\alpha_ {-} n _ {s}, n _ {m}, P _ {0}} = \frac {\xi_ {\alpha , T , m} (n _ {s})}{R _ {T} (n _ {s} , m ; \mathbf {P} _ {0})} + \frac {\xi_ {\alpha , R , n} (n _ {s})}{R _ {R} (n _ {s} , n ; \mathbf {P} _ {0})} \\ \psi_ {\gamma_ {-} n _ {s}, n _ {m}, P _ {0}} = \frac {\xi_ {\gamma , T , m} (n _ {s})}{R _ {T} (n _ {s} , m ; \mathbf {P} _ {0})} + \frac {\xi_ {\gamma , R , n} (n _ {s})}{R _ {R} (n _ {s} , n ; \mathbf {P} _ {0})} \end{array}\tag{A.2}
$$

where 

$$
\begin{array}{l} \xi_ {x, T, m} (n _ {s}) = x _ {c} (n _ {s}) - x _ {0} + x _ {T, m} \cos \alpha (n _ {s}) \cos \gamma (n _ {s}) \\ \xi_ {x, R, n} (n _ {s}) = x _ {c} (n _ {s}) - x _ {0} + x _ {R, n} \cos \alpha (n _ {s}) \cos \gamma (n _ {s}) \\ \xi_ {y, T, m} (n _ {s}) = y _ {c} (n _ {s}) - y _ {0} + x _ {T, m} \sin \alpha (n _ {s}) \\ \xi_ {y, R, n} (n _ {s}) = y _ {c} (n _ {s}) - y _ {0} + x _ {R, n} \sin \alpha (n _ {s}) \\ \xi_ {z, T, m} (n _ {s}) = z _ {c} (n _ {s}) - z _ {0} + x _ {T, m} \cos \alpha (n _ {s}) \sin \gamma (n _ {s}) \\ \xi_ {z, R, n} (n _ {s}) = z _ {c} (n _ {s}) - z _ {0} + x _ {R, n} \cos \alpha (n _ {s}) \sin \gamma (n _ {s}) \\ \xi_ {\alpha , T, m} (n _ {s}) = - x _ {T, m} \big [ \xi_ {x, T, m} (n _ {s}) \sin \alpha (n _ {s}) \cos \gamma (n _ {s}) \\ \qquad + \xi_ {z, T, m} (n _ {s}) \sin \alpha (n _ {s}) \sin \gamma (n _ {s}) \\ \qquad - \xi_ {y, T, m} (n _ {s}) \cos \alpha (n _ {s}) \big ] \\ \xi_ {\alpha , R, n} (n _ {s}) = - x _ {R, n} \big [ \xi_ {x, R, n} (n _ {s}) \sin \alpha (n _ {s}) \cos \gamma (n _ {s}) \\ \qquad + \xi_ {z, R, n} (n _ {s}) \sin \alpha (n _ {s}) \sin \gamma (n _ {s}) \\ \qquad - \xi_ {y, R, n} (n _ {s}) \cos \alpha (n _ {s}) \big ] \\ \xi_ {\gamma , T, m} (n _ {s}) = - x _ {T, m} \big [ \xi_ {x, T, m} (n _ {s}) \cos \alpha (n _ {s}) \sin \gamma (n _ {s}) \\ \qquad - \xi_ {z, T, m} (n _ {s}) \cos \alpha (n _ {s}) \cos \gamma (n _ {s}) \big ] \\ \xi_ {\gamma , R, n} (n _ {s}) = - x _ {R, n} \big [ \xi_ {x, R, n} (n _ {s}) \cos \alpha (n _ {s}) \sin \gamma (n _ {s}) \\ \qquad - \xi_ {z, R, n} (n _ {s}) \cos \alpha (n _ {s}) \cos \gamma (n _ {s}) \big ]. \end{array}\tag{A.3}
$$

In (42) and $( 4 3 ) , \Omega ( n _ { s } )$ is the matrix of the estimated local slant-range errors as 

$$
\begin{array}{c} \Omega (n _ {s}) = \left[ \Delta \hat {R} _ {n _ {s}, 1, 1}, \Delta \hat {R} _ {n _ {s}, 1, 2}, \ldots , \Delta \hat {R} _ {n _ {s}, 1, Q} \right. \\ \left. \Delta \hat {R} _ {n _ {s}, 2, 1}, \ldots , \Delta \hat {R} _ {n _ {s}, 2, Q} \right. \\ \left., \ldots , \Delta \hat {R} _ {n _ {s}, N _ {m}, 1}, \ldots , \Delta \hat {R} _ {n _ {s}, N _ {m}, Q} \right] ^ {T} \end{array}\tag{A.4}
$$

and $\Phi _ { \mathrm { a l l } }$ is the transfer matrix of the slant-range error model and detailed as 

$$
\begin{array}{c} \Phi_ {\text {all}} (n _ {s}) = \left[ \psi_ {n _ {s}, 1, 1} ^ {T}, \psi_ {n _ {s}, 1, 2} ^ {T}, \ldots , \psi_ {n _ {s}, 1, Q} ^ {T}, \psi_ {n _ {s}, 2, 1} ^ {T} \right. \\ \left., \ldots , \psi_ {n _ {s}, 2, Q} ^ {T}, \ldots , \psi_ {n _ {s}, N _ {m}, 1} ^ {T}, \ldots , \psi_ {n _ {s}, N _ {m}, Q} ^ {T} \right] ^ {T}. \end{array}\tag{A.5}
$$

## REFERENCES



[1] C. H. Gierull, “On a concept for an airborne downward-looking imaging radar,” AEU Int. J. Electron. Commun., vol. 53, no. 6, pp. 295–304, 1999. 





[2] J. Klare, M. Weiß, O. Peters, A. Brenner, and J. Ender, “ARTINO: A new high resolution 3D imaging radar system on an autonomous airborne platform,” in Proc. IEEE Int. Geosci. Remote Sens. Symp. (IGARSS), Jul. 2006, pp. 3842–3845. 





[3] G. Li et al., “A new structure-based coregistration method for near-field ground-based MIMO tomographic SAR,” in Proc. IEEE Int. Geosci. Remote Sens. Symp. (IGARSS), Jul. 2019, pp. 3649–3652. 





[4] J. Wang, C. Hu, W. Tian, and R. Wang, “Theoretical analysis and experimental verification of wideband multiple-input multipleoutput imaging radar,” J. Eng., vol. 2019, no. 19, pp. 5896–5900, Oct. 2019. 





[5] W. G. Carrara, R. S. Goodman, and R. M. Majewski, Spotlight Synthetic Aperture Radar: Signal Processing Algorithms. Norwood, MA, USA: Artech House, 1995. 





[6] I. G. Cumming and F. H. Wong, Digital Processing of Synthetic Aperture Radar Data: Algorithms and Implementation. Norwood, MA, USA: Artech House, 2005. 





[7] Y. Deng, C. Hu, W. Tian, and Z. Zhao, “3-D deformation measurement based on three GB-MIMO radar systems: Experimental verification and accuracy analysis,” IEEE Geosci. Remote Sens. Lett., early access, Aug. 13, 2020, doi: 10.1109/LGRS.2020.3014342. 





[8] M. Pieraccini and L. Miccinesi, “Ground-based radar interferometry: A bibliographic review,” Remote Sens., vol. 11, no. 9, p. 1029, Apr. 2019. 





[9] Y. Li, Z. Meng, S. Zhu, Y. Quan, M. Xing, and Z. Bao, “Property analysis of MIMO-based missile-borne forward-looking SAR,” Int. J. Antennas Propag., vol. 2014, pp. 1–9, Jul. 2014. 





[10] R. Feger, A. Haderer, and A. Stelzer, “Experimental verification of a 77-GHz synthetic aperture radar system for automotive applications,” in IEEE MTT-S Int. Microw. Symp. Dig., Mar. 2017, pp. 111–114. 





[11] X. Peng, W. Tan, W. Hong, C. Jiang, Q. Bao, and Y. Wang, “Airborne DLSLA 3-D SAR image reconstruction by combination of polar formatting and regularization,” IEEE Trans. Geosci. Remote Sens., vol. 54, no. 1, pp. 213–226, Jul. 2016. 





[12] G. Xiang, X. Zhang, and J. Shi, “Airborne 3-D forward looking SAR imaging via chirp scaling algorithm,” in Proc. IEEE Int. Geosci. Remote Sens. Symp. (IGARSS), Jul. 2011, pp. 3011–3014. 





[13] J. M. Lopez-Sahcnez and J. Fortuny-Guasch, “3-D radar imaging using range migration techniques,” IEEE Trans. Antennas Propag., vol. 48, no. 5, pp. 728–737, May 2000. 





[14] D. E. Wahl, P. H. Eichel, D. C. Ghiglia, and C. V. Jakowatz, “Phase gradient autofocus—A robust tool for high resolution SAR phase correction,” IEEE Trans. Aerosp. Electron. Syst., vol. 30, no. 3, pp. 827–835, Jul. 1994. 





[15] L. Zhang, Z. Qiao, M.-D. Xing, L. Yang, and Z. Bao, “A robust motion compensation approach for UAV SAR imagery,” IEEE Trans. Geosci. Remote Sens., vol. 50, no. 8, pp. 3202–3218, Feb. 2012. 





[16] J. N. Ash, “An autofocus method for backprojection imagery in synthetic aperture radar,” IEEE Geosci. Remote Sens. Lett., vol. 9, no. 1, pp. 104–108, Jan. 2011. 





[17] J. Chen, M. Xing, G. C. Sun, and Z. Li, “A 2-D space-variant motion estimation and compensation method for ultrahigh-resolution airborne stepped-frequency SAR with long integration time,” IEEE Trans. Geosci. Remote Sens., vol. 55, no. 99, pp. 1–12, Aug. 2017. 





[18] K. A. C. D. Macedo and R. Scheiber, “Precise topography- and aperturedependent motion compensation for airborne SAR,” IEEE Geosci. Remote Sens. Lett., vol. 2, no. 2, pp. 172–176, Apr. 2005. 





[19] P. Prats, A. Reigber, and J. J. Mallorqui, “Topography-dependent motion compensation for repeat-pass interferometric SAR systems,” IEEE Geosci. Remote Sens. Lett., vol. 2, no. 2, pp. 206–210, Apr. 2005. 





[20] Z.-M. Yang, M.-D. Xing, G.-C. Sun, and Z. Bao, “Joint multichannel motion compensation method for MIMO SAR 3D imaging,” Int. J. Antennas Propag., vol. 2015, no. 3, pp. 1–7, Jan. 2015. 





[21] I. Fletcher, C. Watts, E. Miller, and D. Rabinkin, “Minimum entropy autofocus for 3D SAR images from a UAV platform,” in Proc. IEEE Radar Conf. (RadarConf), May 2016, pp. 1–5. 





[22] S. J. Wei, X. L. Zhang, J. Shi, and L. Pu, “Linear array SAR autofocus 3-D imaging via maximum sharpness semidefinite programming,” J. Univ. Electron. Sci. Technol. China, vol. 48, no. 1, pp. 1–7, 2019. 





[23] S. Wei, L. Zhou, X. Zhang, and J. Shi, “Fast back-projection autofocus for linear array SAR 3-D imaging via maximum sharpness,” in Proc. IEEE Radar Conf. (RadarConf), Apr. 2018, pp. 0525–0530. 





[24] Q. Liu, Q. Zhang, W. Hong, L. Su, and J. Liang, “DLSLA 3D SAR motion error compensation and imaging method based on parameter estimation,” J. Radars, vol. 7, no. 16, pp. 730–739, 2018. 





[25] L. M. H. Ulander, H. Hellsten, and G. Stenström, “Syntheticaperture radar processing using fast factorized back-projection,” IEEE Trans. Aerosp. Electron. Syst., vol. 39, no. 3, pp. 760–776, Jul. 2003. 





[26] T. Zeng, Y. Li, Z. Ding, T. Long, D. Yao, and Y. Sun, “Subaperture approach based on azimuth-dependent range cell migration correction and azimuth focusing parameter equalization for maneuvering highsquint-mode SAR,” IEEE Trans. Geosci. Remote Sens., vol. 53, no. 12, pp. 6718–6734, Dec. 2015. 





[27] S. N. Madsen, “Estimating the Doppler centroid of SAR data,” IEEE Trans. Aerosp. Electron. Syst., vol. 25, no. 2, pp. 134–140, Mar. 1989. 





[28] M. P. Hayes and S. A. Fortune, “Recursive phase estimation for image sharpening,” in Proc. Present. Image Vis. Comput., 2005, pp. 1–6. 





[29] T. J. Kragh and A. A. Kharbouch, “Monotonic iterative algorithm for minimum-entropy autofocus,” in Proc. Adapt. Sensor Array Process. (ASAP) Workshop, vol. 53, 2006, pp. 1–38. 





[30] K. Hu, X. Zhang, S. He, H. Zhao, and J. Shi, “A less-memory and high-efficiency autofocus back projection algorithm for SAR imaging,” IEEE Geosci. Remote Sens. Lett., vol. 12, no. 4, pp. 890–894, Apr. 2015. 





[31] J. Wang, “Research on key technologies of array design and signal processing for ground-based MIMO imaging radar,” Ph.D. dissertation, Beijing Inst. Technol., Beijing, China, pp. 61–70. 





[32] P. Samczynski, “Superconvergent velocity estimator for an autofocus coherent MapDrift technique,” IEEE Geosci. Remote Sens. Lett., vol. 9, no. 2, pp. 204–208, Mar. 2012. 



![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/ece0f24d1177e5138614910b0e74a41cfb6f57c88bf8ee87c3252498d795515f.jpg)


Linghao Li (Graduate Student Member, IEEE) was born in Henan, China, in January 1995. He received the B.S. degree in information engineering from Beijing Institute of Technology (BIT), Beijing, China, in 2017, where he is currently pursuing the Ph.D. degree with the Radar Research Laboratory. 

His research interests mainly include the airborne synthetic aperture radar (SAR) 2-D imaging, multi-input multi-output (MIMO) SAR 3-D imaging, and motion compensation. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/81c3b855545db68eae50f702b7bb04eec378a6409b33ec307ebdc2b9f0923f6b.jpg)


Zegang Ding (Senior Member, IEEE) received the B.S. and Ph.D. degrees in electronic engineering from Beijing Institute of Technology (BIT), Beijing, China, in 2003 and 2008, respectively. 

He was a Visiting Scholar with the University of Birmingham, Birmingham, U.K., from January to June 2008 and Tohoku University, Sendai, Japan, from April to July 2016. Since July 2017, he has been a Full Professor with the School of Information and Electronics, BIT. His research interests include synthetic aperture radar (SAR) imaging and system design. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/ef58b35bc95d119473fc24d2788aeb537cb3b9b0bae7baf2eeb61b1091bc6578.jpg)


Yan Wang (Member, IEEE) received the B.S. degree in electronic information engineering and the Ph.D. degree in signal and information processing from the School of Information and Electronic Engineering, Beihang University, Beijing, China, in 2011 and 2016, respectively. 

From 2016 to 2018, he has been a Post-Doctoral Fellow with the Department of Electronic Engineering, Tsinghua University, Beijing. Since 2018, he has been an Assistant Professor with the School of Information and Electronics, Beijing Institute of Technology, Beijing. His research interests include advanced synthetic aperture radar (SAR) imaging techniques, SAR interferometry, and SAR polarimetry techniques. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/c16d87ff275905e1dc8cd4f7f288d9a4142804b5ffc4735126be2d0bef891810.jpg)


Wenbin Gao was born in Jiangxi, China, 1989. He received the B.S. degree in optical information science and technology from Beijing University of Posts and Telecommunications, Beijing, China, in 2012, and the Ph.D. degree in information and communication engineering from Beijing Institute of Technology, Beijing, in 2018. 

Since 2018, he has been a Lecturer with the Department of Electronics and Communication Engineering, Beijing Electronic Science and Technology Institute, Beijing. His research interests include orthogonal frequency-division multiplexing systems, channel estimation, and synthetic aperture radar (SAR) signal processing. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/dcaf49162f2ecfa9fe8080e2a02df5439d21dcbc2d72a6bb5d099466e75751a0.jpg)


Weiming Tian was born in 1983. He received B.S. and Ph.D. degrees from Beijing Institute of Technology, Beijing, China, in 2005 and 2010, respectively. 

He is currently working with the School of Information and Electronics, Beijing Institute of Technology. His research interests include synthetic aperture radar (SAR) systems and signal processing, bistatic SAR synchronization, high-resolution radar systems, real-time radar signal processing, and DInSAR technology. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/4adf6d0ab6cc838dde22df810d91c18d2188e812a975d7285f553b1464aa2e4a.jpg)


Minkun Liu (Graduate Student Member, IEEE) was born in Shanxi, China, in July 1996. He received the B.S. degree in information engineering from Northeastern University, Shenyang, China, in 2018. He is currently pursuing the Ph.D. degree with the Radar Research Laboratory, Beijing Institute of Technology (BIT), Beijing, China. 

His research interest mainly includes the TomoSAR imaging. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/be60d59bbf453033c6663983b44d2ba1f7e6e3b9c8148870d468907c64fbe9fe.jpg)


Tianyi Zhang (Member, IEEE) was born in Hebei, China, in July 1994. He received the B.S. degree in information engineering from Beijing Institute of Technology (BIT), Beijing, China, in 2016, where he is currently pursuing the Ph.D. degree with the Radar Research Laboratory. 

His research interests mainly include the synthetic aperture radar (SAR) imaging and ISAR imaging. 

![image](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/b2cb4839f4e483aaa67c0cc3144c79532afb6de156b1aea02d90eb4077f3a7ce.jpg)


Tao Zeng (Member, IEEE) received the B.S. and Ph.D. degrees from the Department of Electronic Engineering, Beijing Institute of Technology (BIT), Beijing, China, in 1994 and 1999, respectively. 

In 1999, he joined the Teaching Staff of BIT. His research interests include synthetic aperture radar (SAR) imaging technology and real-time radar signal processing. 