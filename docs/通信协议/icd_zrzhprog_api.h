#ifndef _ICD_ZRZH_Sencsor_API_
#define _ICD_ZRZH_Sencsor_API_

#pragma pack(2)

const char LIDAR_IPADDR_DFLT[] = "192.168.20.10" ;
const char RADAR_IPADDR_DFLT[] = "192.168.20.20" ;
const char CAMER_IPADDR_DFLT[] = "192.168.20.30" ;
const char EDGER_IPADDR_DFLT[] = "192.168.20.50" ;  

const char LIDAR_PACK_MARK[8] = "A7C7A5C";  
const char RADAR_PACK_MARK[8] = "B7C7A5C";  
const char CAMER_PACK_MARK[8] = "C7C7A5C";  
const char EDGER_PACK_MARK[8] = "D7C7A5C";  

//TCP port
const int TCP_MESG_IPPORT   = 2008;         //消息数据端口
const int TCP_FAST_IPPORT   = 2009;         //雷达数据端口
const int TCP_SLOW_IPPORT   = 2010;         //导航/IMU 数据端口
const int TCP_GNSS_IPPORT   = 2011;         //GNSS传输端口

//UDP port
const int UDP_MESG_IPPORT   = 2013;     ///< 协议默认监听端口
const int UDP_FAST_IPPORT   = 2014;     ///< 快数据默认上送端口
const int UDP_SLOW_IPPORT   = 2015;     ///< 慢数据默认上送端口
const int UDP_GNSS_IPPORT   = 2016;     ///< GPS消息默认上送端口
const int UDP_HEART_IPPORT  = 2017;     ///< 心跳默认上送端口

const int UDP_ALARM_IPPORT  = 2030;     ///< 时间信息udp端口
const int UDP_IPCFG_IPPORT  = 2018;     ///< 本地监听固定端口用于IP 

/// CMDID字段命令码定义
// 0x0xxx Ask Only, 0x8xxx DO and no-report , 0x9xxx Do and Report
typedef enum ZRZH_CMDID
{
    eZRZHSensor_CMDNULL = 0x0000,

    // Command Commands
    eZRZHSensor_Config  = 0x0011,   ///< （re）load config
    eZRZHSensor_Reinit  = 0x0012,   ///<
		eZRZHSensor _HrtBeat  = 0x0021,      
    eZRZHSensor _LidMeta  = 0x0022,      
    eZRZHSensor_Prgstart  = 0x0031,   ///<
		eZRZHSensor_Prgtune   = 0x0032,   ///<
		eZRZHSensor_Prgstop   = 0x003F,   ///<
    //LiDAR Commands and Message
    eZRZHLiDAR_Config  = 0x1011,   ///< 
    eZRZHLiDAR _ReInit  = 0x1012,   ///<
		eZRZHLiDAR _HrtBeat  = 0x1021,        
    eZRZHLiDAR _LidMeta  = 0x1022,      
    eZRZHLiDAR _Prgstart  = 0x1031,   ///<
		eZRZHLiDAR _Prgtune   = 0x1032,   ///<
		eZRZHLiDAR _Prgstop   = 0x103F,   ///<
    ///< Radar
    eZRZHRADAR_Config  = 0x2011,   ///< 
    eZRZHRADAR _ReInit  = 0x2012,   ///<
		eZRZHRADAR _HrtBeat  = 0x2021,      
    eZRZHRADAR _LidMeta  = 0x2022,      
    eZRZHRADAR _Prgstart  = 0x2031,   ///<
		eZRZHRADAR _Prgtune   = 0x2032,   ///<
		eZRZHRADAR _Prgstop   = 0x203F,   ///<
    ///< Camera
    eZRZHCAMERA_Config  = 0x3011,   ///< 
    eZRZHCAMERA _ReInit  = 0x3012,   ///<
		eZRZHCAMERA _HrtBeat  = 0x3021,      
    eZRZHCAMERA _LidMeta  = 0x3022,      
    eZRZHCAMERA _Prgstart  = 0x3031,   ///<
		eZRZHCAMERA _Prgtune   = 0x3032,   ///<
		eZRZHCAMERA _Prgstop   = 0x303F,   ///<
} Sensor_CMDID_E ;

typedef enum _MACHINE_ { // SCDSCN_STATE_E， 
    //0
    eStateMachine_NULL  = 0 ,
    //1 启动状态
eStateMachine_IDLE  = 1 ,   
//2 自检状态
    eStateMachine_INIT  = 2 ,   
    //3 就绪状态
    eStateMachine_Ready = 3 ,   // 
    //4
    eSatatMachine_PROG  = 4 ,   // programming
    //5 采样状态
eStateMachine_ACTN  = 5 ,   //
//9
    eStateMachine_STOP  = 9 ,   
    //10 错误状态
    eStateMachine_ERROR = 10 ,  
} Scada_StatMachine_E; 
;

typedef struct CSYSTEMTIME
{ // 16 bytes
    uint16_t tm_sec ;       /* Seconds (0-60) */
    uint16_t tm_min ;       /* Minutes (0-59) */
    uint16_t tm_hour;       /* Hours (0-23) */
    uint16_t tm_mday;       /* Day of the month (1-31) */
    uint16_t tm_mon ;       /* Month (0-11) */
    uint16_t tm_year;       /* Year - 1900 */
    uint32_t tm_msec ;      /* before: wMilliseconds */
} CSYSTEMTIME_S ;

typedef struct { 
    Scada_StatMachine_E scada_stat ;
    struct { //sensor data 
        uint16_t intens_min , intens_max;
        float ranges_min , ranges_max ;             
        float fAtg , fdiv ;
    } ;
    struct { //envir data 
        float temp_snr , temp_core ;   // 温度，unit: °C
        float hemi_a, hemi_b ;
    } ;
    struct {
        float data_rate ;       //MB/sec
        float data_volumn ;     //MB
   } ;
} Sensor_Statistic_S ;

///< 心跳包包头标志
#define HEART_PKG_FLAG 0xE4E3E2E1
typedef struct  {
    uint32_t pckg_flag ;        ///< 包标志, HEART_PKG_FLAG
    uint32_t pckg_numb ;        ///< 包号,每包+1
    // Device Config - Scada_Child_Class() 
    uint16_t edev_type  ;       // SCADA_BUSDEV_TYPE, m_escada, idevice_type
    uint16_t esub_model ;       // 硬件子版本, //! hwVer[8]
    uint32_t reserved_1 ;       //   
    uint16_t hrtbt_msec ;       // in msec
    uint16_t scada_stat ;       // Scada_StatMachine_E 
    // Data Out Format - 
    uint16_t reserved_2 ;       // 
    uint16_t edata_flow ;       // data flow, data_type 
    uint16_t epack_form ;       // Protocol_Level_E
    uint16_t epack_size ;       // 
    uint32_t reserved_3 ;    			   ///< 32 bits
    uint32_t reserved_4 ;    			   ///< 32 bits
    uint32_t reserved_5 ;    			   ///< 32 bits
    uint32_t reserved_6 ;    			   ///< 32 bits
    uint32_t reserved_7 ;    			   ///< 32 bits
    uint32_t digital_temp;      ///< bit31-16: fpga_temp
    float apd_temp ;            ///< 温度A in degree
float core_temp ;           ///< 温度B in degree
float snr_temp ;            ///< 温度C in degree    
float hemi_snra , hemi_snrb ;   ///< 湿度 %
    // Time and Sync.
    uint16_t lifeTime ;     	    // hours
    uint16_t reserved_s1 ;      // hours
    uint64_t clock_count ;      ///< 100MHz, 设备时钟计数值
    uint64_t opsys_time ;       ///< unixTmStamp, 设备内部时间,高4字节s,低4字节us
    unsigned char gnss_time[8] ;    ///< GPS时间,暂未用到
} ZRZH_HeartBeat_S ;

typedef struct SCDCMD_PROGRM {  

} SCDCMD_PROGRAM_S, SCDRPT_PROGRAM_S ;

//1、结构体大小不能大于256字节
//2、只能使用基本数据类型
//3、不能创建需要指向自定义结构体的指针，可以使用指向基本类型的指针
typedef union {
    char zrzh_string[256]  ;
    //! endEnv, envRprt, rptSync, cmdSync, snycCtrl, imuinfo & imuresp, envCtrl  synData ;  
    SNRRPT_TIMEPOS_S     tm_position ;       // cmdTmPos , rptTmPos;
    Sensor_Heartbeat_S   heart_beat ;        // 心跳包   
    Sensor_Programer_S   do_program ;        // prgCtrl, prgRprt //上位机控制用这个
    Sensor_Statistic_S   data_report ;       //! rptStatstc
} COMMAND_BODY_U ;

typedef struct  { 
    struct  { // _HEAD_: 
        const char sync_string[8] = "A7C7A5C" ;          ///< 同步字，固定值
        Sensor_CMDID_E cmdID ;                           ///< 
        uint16_t cmd_isask ;                             ///< reqid，命令包的请求ID，回复ID也用此，
        uint16_t rsv_short ;                             ///< 保留字
        const uint16_t head_size = 8 + sizeof(ZRZH_ID_E) + sizeof(uint16_t)*4 + sizeof(uint32_t) ;
        uint16_t body_size  = sizeof(COMMAND_BODY_U) ;   ///< 大于sizeof(COMMAND_BODY_U)有效
        uint32_t check_sum;                              ///< 协议包(body_uni / body_str) crc32校验值
    } ; //24 bytes
    union {
        COMMAND_BODY_U body_uni ;
        char * body_str ;               //
    } ;
} ZRZHSensor_CMDRPT_S; 

#pragma pack()

#endif
