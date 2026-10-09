#ifndef _ICD_ZRZHDATA_API_
#define _ICD_ZRZHDATA_API_

#pragma pack(2)

typedef struct Sensor_DataHeader_       // 公共报文头
{
    uint16_t sync_word ;     		       	// 同步字 0xFFEE
    uint16_t msg_id ;         		      // 协议编号
    uint16_t msg_len ;       		        // body长度，不包括包头和包尾
    uint16_t msg_no ;         		      // 报文序号    
    union {                             // timestamp
		uint64_t clock_stamp;		            // 100MHz clock_counter ;
		uint64_t utime_stamp;		            // Byte7~4为s值， Byte3~0为ns值
    } ;
} Sensor_DataHeader_S;	//16 bytes

typedef struct L3_Common_Header				//通用L3结构体
{
	uint32_t t_offset;            	    //时间偏移, 0
	uint16_t fire_itval ;    	        	//并发组间的发光间隔, 单位是100M clock count    
	uint16_t temp_Sens ;                //传感器温度, unit: 0.01 ℃, his: temp_pack
	uint8_t  echo_mode ;			          //数据模式 
	uint8_t  reserv_1[3] ;			        //保证2字节对齐
	float 	 s_angle;            	      //L3P 水平角，DOM水平扫描角, 单位0.01°
	float 	 z_angle;            	      //L3P 竖直角，DOM垂直扫描角, 单位0.01°
	uint8_t  mirror_id;                 //编号
	uint8_t  unit_id_first;             //第一个点的组编号
	uint8_t  reserv_2[6];			          //保证2字节对齐	                                    ///
 	uint8_t  chnl_num;                  //并发通道数  ICF =8，CK =2 ; DOME=1
	uint8_t  unit_num;                  //并发组数    ICF =8，CK =16 ;DOME=4
	uint16_t point_num ;			          //packeage 点个数 ：128
} L3_Pack_Header_S ; 			            //32 Byte

typedef struct L3_ChnlPoint_                //L3 Block
{
	uint8_t echo_tag ;			            // bit7:4 echo no. 3:0 置信度
	uint8_t reflect ;			              // 反射率
	int64_t x : 22 ;			              // x 单位mm
	int64_t y : 22 ;			              // y 单位mm
	int64_t z : 20 ;			              // z 单位mm
	L3_ChnlPoint_()
	{
		echo_tag = 0;
		reflect = 0;
		x = 0;
		y = 0;
		z = 0;
	}
} L3_Chnl_Point_S; 	                         // 10 Byte

const int32_t L3PACK_POINTS_NUM = 128 ;		// L3_POINTS_NUM
typedef struct L3_Common_Pack_Stamp
{
	Sensor_DataHeader_S _header; 			     //16 bytes
	L3_Pack_Header_S l3_header;				     //32 bytes
	L3_Chnl_Point_S  l3_points[L3PACK_POINTS_NUM];	 //1280 bytes
} L3_PointPack_S , L3_Common_Pack_S ;            //1328 Bytes

// const size_t L3_PACK_SIZE = sizeof(L3_PointPack_S);

typedef struct L1IMU {
	float  accel_x;                              // x轴方向加速度
	float  accel_y;                              // y轴方向加速度
	float  accel_z;                              // z轴方向加速度
	float  gyro_x;
	float  gyro_y;
	float  gyro_z;
	float  roll;
	float  pitch;
	float  yaw;
	float mag_x;                                 //磁力计x
	float mag_y;
	float mag_z;
	L1IMU()
	{
		accel_x = 0;
		accel_y = 0;
		accel_z = 0;
		gyro_x = 0;
		gyro_y = 0;
		gyro_z = 0;
		roll = 0;
		pitch = 0;
		yaw = 0;
		mag_x = 0;
		mag_y = 0;
		mag_z = 0;
	}
}L1IMU_S;

typedef struct GPSINFO
{
	float longitude;           //经度
	float latitude;            //纬度
	float speed;               //地面速度 km/s
	float azimuth_angle;       //地面航向角
}GPSINFO_S;

//----------倾角仪---------
typedef struct Inclinometer
{
	//uint64_t timestamp;
	float roll;
	float pitch;
	float yaw;
	//float angspd_x;//角速度x
	//float angspd_y;//角速度y
	//float angspd_z;//角速度z
	//float apa_x;//轴面角x
	//float apa_y;//轴面角y
	//float apa_z;//轴面角z
	//float temp;//传感器温度
}Inclinometer_S; 

typedef struct SLOW_COMMON_DATAOUT      //通用满数据协议结构体
{
	Sensor_DataHeader_S msg_header;               //慢数据头
	union {
		L1IMU_S imu;                             // 非平凡成员（有自定义构造）
		GPSINFO_S gps;                           // 平凡成员（无自定义构造）
		Inclinometer_S inclino;                  // 平凡成员（无自定义构造）
	};                          
	SLOW_COMMON_DATAOUT() : imu() {              //显式初始化 imu
		                                         // 可选：初始化包头（避免未初始化的垃圾值，按协议要求设置）
		msg_header.sync_word = 0xFFEE;           // 同步字（协议指定）
		msg_header.msg_id = 0;                   // 按需设置，若未知可设0
		msg_header.msg_len = 0;                  // 后续填充实际长度
		msg_header.msg_no = 0;                   // 报文序号，初始化为0
		msg_header.clock_stamp = 0;              // 时间戳初始化为0
	}
} SLOW_COMMON_DATAOUT_S;

#pragma pack()

#endif //_ICD_OPENDATA_API_