#ifndef _ICD_ZRZH_GROUND_API_
#define _ICD_ZRZH_GROUND_API_

#include <cstdint>

#pragma pack(push, 2)

static constexpr char EDGER_PACK_MARK[8] = "D7C7A5C";

static constexpr int TCP_MESG_IPPORT = 2008;
static constexpr int UDP_MESG_IPPORT = 2013;
static constexpr int UDP_SLOW_IPPORT = 2015;
static constexpr int UDP_HEART_IPPORT = 2017;
static constexpr int UDP_ALARM_IPPORT = 2030;

static constexpr std::uint32_t HEART_PKG_FLAG = 0xE4E3E2E1;
static constexpr std::uint16_t ZRZH_GROUND_HEAD_SIZE = 24;
static constexpr std::uint16_t ZRZH_GROUND_BODY_MAX_SIZE = 256;

enum ZRZH_TARGET_DEVICE_E : std::uint16_t {
    eZRZHGroundTarget_EDGER = 0x0001,
    eZRZHGroundTarget_LiDAR = 0x0002,
    eZRZHGroundTarget_RADAR = 0x0003,
    eZRZHGroundTarget_CAMERA = 0x0004,
};

enum ZRZH_GROUND_ACK_STATE_E : std::uint16_t {
    eZRZHGroundAck_Rejected = 0,
    eZRZHGroundAck_Accepted = 1,
};

enum ZRZH_GROUND_REJECT_E : std::uint16_t {
    eZRZHGroundReject_None = 0,
    eZRZHGroundReject_Checksum = 1,
    eZRZHGroundReject_CmdUnsupported = 2,
    eZRZHGroundReject_DeviceUnsupported = 3,
    eZRZHGroundReject_NotController = 4,
    eZRZHGroundReject_BoxBusy = 5,
    eZRZHGroundReject_BadParam = 6,
    eZRZHGroundReject_StateDenied = 7,
};

enum Scada_StatMachine_E : std::uint16_t {
    eStateMachine_NULL = 0,
    eStateMachine_IDLE = 1,
    eStateMachine_INIT = 2,
    eStateMachine_Ready = 3,
    eStateMachine_PROG = 4,
    eStateMachine_ACTN = 5,
    eStateMachine_STOP = 9,
    eStateMachine_ERROR = 10,
};

struct CSYSTEMTIME_S {
    std::uint16_t tm_sec;
    std::uint16_t tm_min;
    std::uint16_t tm_hour;
    std::uint16_t tm_mday;
    std::uint16_t tm_mon;
    std::uint16_t tm_year;
    std::uint32_t tm_msec;
};

struct Sensor_Statistic_S {
    std::uint16_t scada_stat;
    std::uint16_t intens_min;
    std::uint16_t intens_max;
    float ranges_min;
    float ranges_max;
    float fAtg;
    float fdiv;
    float temp_snr;
    float temp_core;
    float hemi_a;
    float hemi_b;
    float data_rate;
    float data_volumn;
};

struct ZRZH_HeartBeat_S {
    std::uint32_t pckg_flag;
    std::uint32_t pckg_numb;
    std::uint16_t edev_type;
    std::uint16_t esub_model;
    std::uint32_t reserved_1;
    std::uint16_t hrtbt_msec;
    std::uint16_t scada_stat;
    std::uint16_t reserved_2;
    std::uint16_t edata_flow;
    std::uint16_t epack_form;
    std::uint16_t epack_size;
    std::uint32_t reserved_3;
    std::uint32_t reserved_4;
    std::uint32_t reserved_5;
    std::uint32_t reserved_6;
    std::uint32_t reserved_7;
    std::uint32_t digital_temp;
    float apd_temp;
    float core_temp;
    float snr_temp;
    float hemi_snra;
    float hemi_snrb;
    std::uint16_t lifeTime;
    std::uint16_t reserved_s1;
    std::uint64_t clock_count;
    std::uint64_t opsys_time;
    unsigned char gnss_time[8];
};

enum ZRZH_GROUND_CMDID_E : std::uint32_t {
    eZRZHGround_CMDNULL = 0x4000,
    eZRZHGround_Config = 0x4011,
    eZRZHGround_Reinit = 0x4012,
    eZRZHGround_HrtBeatQry = 0x4021,
    eZRZHGround_MetaQry = 0x4022,
    eZRZHGround_Prgstart = 0x4031,
    eZRZHGround_Prgtune = 0x4032,
    eZRZHGround_Prgstop = 0x403F,
    eZRZHGround_Ack = 0x4091,
    eZRZHGround_Nack = 0x409F,
    eZRZHGround_BoxHeartBeat = 0x4121,
    eZRZHGround_DeviceStat = 0x4122,
    eZRZHGround_DataStat = 0x4123,
    eZRZHGround_Alarm = 0x4130,
};

struct ZRZHGround_HEAD_S {
    char sync_string[8];
    std::uint32_t cmdID;
    std::uint16_t cmd_isask;
    std::uint16_t rsv_short;
    std::uint16_t head_size;
    std::uint16_t body_size;
    std::uint32_t check_sum;
};

inline constexpr ZRZHGround_HEAD_S make_ground_head(std::uint32_t cmd_id, std::uint16_t req_id, std::uint16_t body_size) {
    return {{'D', '7', 'C', '7', 'A', '5', 'C', '\0'}, cmd_id, req_id, 0, ZRZH_GROUND_HEAD_SIZE, body_size, 0};
}

struct ZRZHGround_CtrlReq_S {
    std::uint16_t ground_id;
    std::uint16_t target_device;
    std::uint16_t target_slot;
    std::uint16_t ctrl_flags;
    std::uint16_t param_type;
    std::uint16_t param_size;
    char param_data[244];
};

struct ZRZHGround_Ack_S {
    std::uint16_t ground_id;
    std::uint16_t target_device;
    std::uint16_t ack_state;
    std::uint16_t reject_reason;
    std::uint16_t box_stat;
    std::uint16_t reserved_1;
};

struct ZRZHGround_DeviceStat_S {
    std::uint16_t target_device;
    std::uint16_t online_state;
    std::uint16_t scada_stat;
    std::uint16_t alarm_flags;
    std::uint16_t last_cmd_id;
    std::uint16_t last_cmd_reqid;
    std::uint32_t reserved_1;
    std::uint64_t last_update_time;
};

struct ZRZHGround_DataStat_S {
    std::uint16_t target_device;
    std::uint16_t reserved_1;
    Sensor_Statistic_S data_report;
};

struct ZRZHGround_Alarm_S {
    std::uint16_t target_device;
    std::uint16_t alarm_level;
    std::uint16_t alarm_code;
    std::uint16_t alarm_stat;
    std::uint64_t alarm_time;
    char alarm_text[240];
};

union ZRZHGround_BODY_U {
    char raw[ZRZH_GROUND_BODY_MAX_SIZE];
    ZRZHGround_CtrlReq_S ctrl_req;
    ZRZHGround_Ack_S ctrl_ack;
    ZRZH_HeartBeat_S box_heart;
    ZRZHGround_DeviceStat_S device_stat;
    ZRZHGround_DataStat_S data_stat;
    ZRZHGround_Alarm_S alarm;
};

struct ZRZHGround_MSG_S {
    ZRZHGround_HEAD_S head;
    ZRZHGround_BODY_U body;
};

static_assert(sizeof(ZRZHGround_HEAD_S) == ZRZH_GROUND_HEAD_SIZE, "unexpected ground header size");
static_assert(sizeof(Sensor_Statistic_S) == 46, "unexpected sensor statistic size");
static_assert(sizeof(ZRZH_HeartBeat_S) == 100, "unexpected heartbeat size");
static_assert(sizeof(ZRZHGround_CtrlReq_S) == 256, "unexpected ctrl_req size");
static_assert(sizeof(ZRZHGround_Ack_S) == 12, "unexpected ack size");
static_assert(sizeof(ZRZHGround_DeviceStat_S) == 24, "unexpected device_stat size");
static_assert(sizeof(ZRZHGround_DataStat_S) == 50, "unexpected data_stat size");
static_assert(sizeof(ZRZHGround_Alarm_S) == 256, "unexpected alarm size");
static_assert(sizeof(ZRZHGround_BODY_U) == ZRZH_GROUND_BODY_MAX_SIZE, "unexpected ground body size");
static_assert(sizeof(ZRZHGround_MSG_S) == 280, "unexpected ground message size");

#pragma pack(pop)

#endif
