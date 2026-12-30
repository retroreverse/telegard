unit Common;

{$A+,B+,F+,G-,I-,O-,R-,S-,V-}

interface

uses TimeJunk;

{ Released Telegard 3.01 file and interchange record definitions. }
{$I TGRECORD.INC}

type
  AreaMapEntry = array[0..1] of Integer;
  { Version 6 on-disk layout. The compiled reader tests flags at $7C. }
  TGNodeDataRec = record
    Net, Node, Cost: Integer;
    Name: array[0..33] of Char;
    Phone: array[0..39] of Char;
    City: array[0..29] of Char;
    Password: array[0..7] of Byte;
    RealCost, HubNode: Integer;
    Rate: Byte;
    Modem: set of ModemTypes;
    Flags: set of NodeFlags;
    Reserved: array[1..3] of Byte;
  end;
  FileExtData = packed record
    FileName: String[12];
    Lines: array[1..5] of String[45];
    NextLink: LongInt;
    Reserved: array[1..10] of Byte;
  end;
  FileDescription = array[1..5] of packed record
    NextLink: LongInt;
    case Byte of
      0: (Text: String; Flags: Byte);
      1: (FileName: String[12]; Lines: array[1..5] of String[45]);
      2: (Disk: FileExtData);
  end;
  CharSet = set of Char;
  astr = String[120];
  TLangText = array[1..65520] of Char;
  PLangText = ^TLangText;
  MsgScanRec = packed record
    ReadNew, ReadAll: Boolean;
  end;
  MsgTextBuffer = array[1..65535] of Char;
  PMsgTextBuffer = ^MsgTextBuffer;
  BufferedFileRead = packed record
    Data: array[1..128] of Char;
    Position, Count: Integer;
  end;

  { Current message header (shared by the message base overlays). Only the
    fields used by matched units are named. }
  MsgHdrRec = record
    r00: array[$00..$23] of Byte;
    date: LongInt;                    { +$24 unix time written }
    r28: array[$28..$33] of Byte;
    attr: set of 0..31;               { +$34 attribute bits (0 local, 31 deleted) }
  end;
  PMsgHdrRec = ^MsgHdrRec;
  CmdArray = array[1..maxmenucmds] of commandrec;
  PCmdArray = ^CmdArray;

{ Shared globals identified from call sites. The target addresses are in
  re/dseg.toml. TPC assigns the addresses of these declarations at link time. }
type
  QueueEntries = array[1..maxqueue] of QueueRec;
  PQueueEntries = ^QueueEntries;
  TSysopValues = array[1..25] of LongInt;
  NodeActivityRecord = packed record
    Started: LongInt;
    HourlyMinutes: array[0..23] of Word;
    WeeklyMinutes: array[0..6, 0..71] of Word;
  end;

var
  MsgScanFile: file of MsgScanRec;
  FileBase: file of FBRec;
  FileExtFile: file of FileExtData;
  FileScanFile: file of FBScanRec;
  QueueFile: file of QueueRec;
  NodeActivityFile: file of NodeActivityRecord;
  ArchiveFile: file of ArchiveRec;
  MsgAreaFile: file of MAreaRec;
  ChatCapture: Text;
  GroupFile: file of confrec;
  DriveTableFile: file of DriveRec;
  EventFile: file of EventRec;
  UserIDIndex: file of IDIdxRec;
  LangFile: file of LanguageRec;
  LastOnFile: file of LCallers;
  LevelFile: file of LevelsRec;
  MacroFile: file of MacroRec;
  SysopMacroFile: file of SMacroRec;
  ModemFile: file of ModemRec;
  UserNameIndex: file of UserIdxRec;
  NetworkFile: file of NetworkRec;
  ProtFile: file of ProtRec;
  ShortMsgFile: file of ShortMsgRec;
  ConfigFile: file of ConfigRec;
  SystemFile: file of SystemRec;
  trapfile: Text;
  FileAreaFile: file of FAreaRec;
  UserFile: file of UserRec;
  VoteFile: file of VoteRec;
  HistoryFile: file of HistoryRec;
  MessageAreaMap: file of AreaMapEntry;
  FileAreaMap: file of AreaMapEntry;
  Archive: ArchiveRec;
  Groups: confrec; { GROUPS.DAT, indexed '@'..'Z' }
  CurrentLevel: LevelsRec;
  CurLanguage: LanguageRec;
  Macros: MacroRec;
  SysOpMacros: SMacroRec;
  Modem: ModemRec;
  NetworkSettings: NetworkRec;
  Protocol: ProtRec;
  Config: ConfigRec;
  ThisUser: UserRec;
  History: HistoryRec;
  SystemSettings: SystemRec;
  SysopValues: TSysopValues; { selectable values at indices 1..25 }
  LangIndex: array[1..2048] of Word;
  LangText: PLangText;
  NodeNumber: Integer;
  NodeFile: file of NodesRec;
  NodeData: NodesRec;
  choptime: LongInt;
  extratime: LongInt;
  FreeTime: LongInt;
  EventList: ^EventRec;
  CurrentFileAreaNum: Integer;
  HasFileAreaCommand: Boolean;
  Drives: DriveRec;
  CurrentFileArea: FAreaRec;
  FileAreaReserve: LongInt;
  maxulb: Integer;
  newdate: LongInt;
  FileAreaCount: LongInt;
  FileAreaBytes: LongInt;
  UploadCount, DownloadCount: Byte;
  UploadQueue, DownloadQueue: PQueueEntries;
  SessionDownloadKB, SessionUploadKB: LongInt;
  SessionDownloads, SessionUploads: Word;
  board: LongInt; { current message area number }
  mlastread: LongInt;
  lomsg: LongInt; { first message number in area }
  himsg: LongInt; { last message number in area }
  msglen: LongInt;
  CurrentMsgArea: MAreaRec;
  HasMessageAreaCommand: Boolean;
  MsgAreaReserve: array[1..10] of Byte;
  curmsg: LongInt; { -1 when the loaded message is empty }
  lastscan: LongInt;
  msgbuf: PMsgTextBuffer;
  skiptab: array[Char] of Byte;
  StartupText: array[1..4] of String[40];
  numboards: LongInt; { message area count }
  cmdr: PCmdArray; { commands of the loaded menu }
  MenuOverridePath: String;
  MenuReload: Boolean;
  PreviousMenuPath: String;
  menur: menurec; { header of the loaded menu }
  MenuStack: array[1..8] of String[12];
  MenuDepth: Integer;
  inhelp: Boolean; { set while the menu help file is shown }
  noc: Integer; { number of commands on the menu }
  LastMenuInput: String;
  IemsiSession: IemsiRec;
  iemsiok: Byte;
  PresetBaud: LongInt;
  doorbatch: String[150];
  buf: String;
  ChatReasonText: String;
  chatt: Integer;
  chelplevel: Byte; { current help level (2/3 = generic menus) }
  FirstMenuCommands: String;
  curco: Byte;
  curconf: Char; { current group (conference) }
  BBSExitLevel: Byte;
  OperatingEnvironment: String[10];
  DosVersionText: String[10];
  HardwareSpecification: String[40];
  HardwareReserve: Byte;
  CurrentLevelCode: Char;
  lil: Integer;
  ChatCarry: String;
  pap: Integer;
  TemporarySysOp: Boolean;
  spd: String[6];
  TransferRateBoost: Boolean;
  StartDir: String;
  DataDir: String;
  ConfigDir: String;
  ShellReserve: LongInt;
  LastShellReturn: LongInt;
  timeon: LongInt;
  CurrentUserNum: LongInt;
  BBSVersionText: String[15];
  RegistrationName: String[20];
  SessionCallerNumber: LongInt;
  scrlines: ShortInt; { -1 until a screen height is chosen }

{ Initialized shared flags (typed constants in the low DGROUP data). }
const
  locknotify: Byte = 30;
  lockretries: Byte = 0;
  locktimeout: Byte = 90;
  lockdelay: Byte = 0;
  abort: Boolean = False;
  keepabort: Boolean = True;
  beepend: Boolean = False;
  CountryCode: Byte = 0;
  CapturingChat: Boolean = False;
  inchat: Boolean = False;
  ChatRequested: Boolean = False;
  chatcall: Boolean = False;
  cwindowon: Boolean = False;
  logoffnow: Boolean = False;
  doneafternext: Boolean = False;
  ExitRequested: Boolean = False;
  PackQWKAtStartup: Boolean = False;
  resetqwk: Boolean = False;
  exiterrors: Byte = 254;
  StartupSuccessLevel: Byte = $FF;
  tshuttlelogon: Byte = 0;
  SortAtStartup: Boolean = False;
  nextpause: Byte = $FF;                { one-shot pause mode for pfl }
  HangUp: Boolean = True;
  hxlogoff: Boolean = False;
  next: Boolean = False;
  qwkscan: Boolean = False;
  ScanAreaLoad: Boolean = False;
  inbank: Boolean = False;
  RemoteSession: Boolean = False;
  timecheck: Boolean = False;
  inwfcmenu: Boolean = False;
  topwin: Byte = 1;
  RegisteringUser: Boolean = False;
  AboutScreenShown: Boolean = False;
  MsgAreaChanged: Boolean = False;
  lastnodechk: LongInt = 0;             { time of the last node message check }
  localioonly: Boolean = False;
  macok: Boolean = False;
  MenuOverride: Boolean = False;
  PrintfOk: Boolean = True;
  readboard: Integer = -1;
  readuboard: Integer = -1;
  onekcr: Byte = 1;
  outcom: Boolean = False;
  pausemode: Byte = 1;
  ChatEcho: Boolean = False;
  allowmci: Boolean = True;
  ExitAfterCall: Boolean = False;
  shutupchatcall: Boolean = False;
  slogging: Boolean = True;             { are we outputting to the SysOp log? }
  localkeys: Boolean = True;            { local SysOp function keys enabled }
  LocalSysOpOverride: Boolean = True;
  trapping: Boolean = False;
  UnpackQWKAtStartup: Boolean = False;
  useron: Boolean = False;
  inuseredit: Boolean = False;
  showkludge: Boolean = False;
  wantout: Boolean = True;
  CriticalErrorFound: Boolean = False;
  wasnewuser: Boolean = False;
  TransferProtocol: Char = '!';


function ReadBufferedChar(var F: File; var Buffer: BufferedFileRead; var Ch: Char): Boolean;
procedure WriteConsoleText(S: String);
function ScriptInputIdle: Boolean;
procedure ReadValidationLevel(Level: Char);
procedure OpenFile(var F; FMode, RecSize: LongInt); { $029D }

function ltime: LongInt; { $050F }
function FormatTimeStamp(Fmt: String; T: LongInt): String; { $0545 }
function str2ufmt(S: String): String;
function ufmt2str(S: String): String;
function date: String; { $06B0 }
function ctime(T: LongInt): String; { $06D4 }
function etime(T: LongInt): String; { $0700 }
function aonoff(B: Boolean; S1, S2: String): String; { $0782 }

function value(S: String): LongInt; { $07DD }
function isdigit(C: Char): Boolean;
function cstrl(L: LongInt): String; { $0895 }
function zeropad(L: LongInt; N: Integer): String; { $08C1 }
function mn(L, Width: LongInt): String; { $08F3 }
function mnr(L, W: LongInt): String; { $0925 }
function mci(S: String): String; { $0957 }
function colorcode(B: Byte): String; { $09C4 }
function centre(S: String; W: Integer): String; { $09EE }
function FormatNumber(L: LongInt; Width: Byte): String; { $0A34 }
function trim(S: String): String; { $0A9F }
function stripname(S: String): String; { $0AE2 }
function mln(S: String; Len: Integer): String; { $0B25 }

function lenn(S: String): Integer; { $0B6B }
function rtrim(S: String): String;
function replicate(S: String; N: Integer): String; { $0CAF }
function stripcolor(o: String): String; { $0D38 }
function onoff(Value: Boolean): String;
function allcaps(S: String): String; { $0DA7 }
function substitute(S, Find, Repl: String): String; { $0DEA }
function syn(B: Boolean): String; { $0E55 }
function cstr(i: LongInt): String; { $0F95 }
procedure setparam(N: Byte; S: String); { $1016 }

procedure clearparams; { $104B }

function okansi: Boolean;
function okavatar: Boolean;
procedure cls; { $1065 }
procedure nl; { $10A9 }

procedure keyprompt(A, B: Byte; S1, S2: String); { $10BD }
procedure sprompt(S: String); { $1108 }
procedure sprint(S: String); { $1137 }
procedure print(S: String); { $1166 }
procedure lprint(S: String); { $11C4 }
procedure lprompt(S: String); { $11F3 }

procedure lprintacr(S: String); { $1222 }
procedure lpromptn(N: Word); { $1251 }

procedure lprintn(N: Word); { $1260 }

function cmbase(B: Boolean; Area: Integer): Integer;
procedure newcomptables; { $12E9 }
function intime(t, t1, t2: LongInt): Boolean; { $14A9 }
procedure changeboard(Area: Word);
procedure loadboard(N: Integer); { $168A }
function cso: Boolean; { $1965 }
function freek(Drive: Integer): LongInt; { $199F }
procedure checkhangup; { $19CA }
function cinkey: Char;
procedure sendcom1(C: Char); { $1A92 }
function audiohours: Boolean; { $1D68 }
procedure syslog(S: String); { $1DC2 }
procedure lcolor(B: Byte); { $1E05 }
procedure pr1(S: String); { $1E19 }
procedure setc(C: Byte); { $1E71 }
function pynq(S: String; Def: Boolean): Boolean; { $25D9 }
procedure onek(var C: Char; S: String); { $2682 }
procedure acch(Key: Char; var Flags: UFlags);
procedure wkey; { $274E }
procedure pfl(FN: astr); { $2877 }
function exist(FN: astr): Boolean; { $2BA9 }
procedure kill(FN: String); { $2D28 }
procedure printf(FN: astr); { $3318 }

function aacs1(U: UserRec; S: String; Level: Byte): Boolean; { $3FF5 }
function aacs(S: String): Boolean; { $4436 }

procedure pausescr; { $4472 }
function LangStr(N: Word): String; { $46C1 }
function LangChar(N, I: Word): Char; { $4768 }

procedure printfile(Path: astr);

function extractword(S: String; Index: Byte): String;
function ltrim(S: String): String;
procedure nlpause;

function sqoutsp(S: String): String;
procedure changefileboard(Area: Word);
function so: Boolean;

function ReadSystemSettings: Boolean;
procedure WriteSystemSettings;
procedure screendump(var F: Text);
procedure schangewindow(Show: Boolean; WindowType: Integer);
procedure tleft;
procedure topscr;
procedure sl1(S: String);

procedure getkey(var C: Char);
procedure outchar(C: Char);
function sysop: Boolean;
function mbaseac(Area: Integer): Boolean;
procedure loadfileboard(Area: Integer);
function fbaseac(Area: Integer): Boolean;

function nextevent(Chat: Boolean): Integer;
function eventtime(Index: Integer): LongInt;

function yesno(B: Boolean): String;

function str2unix(DateText: String): LongInt;

procedure movefile1(SourceName, TargetName: String);

function flock(var F; Start, Count: LongInt): Boolean;

procedure funlock(var F; Start, Count: LongInt);

function crc32str(S: String): LongInt;

function lowcase(S: String): String;

procedure OpenSysOpLog;

function verline(Mode: Word): String;

procedure statline(S: String);

function dt2unix(Stamp: DateTimeRec): LongInt;
function unix2ufmt(Stamp: LongInt): String;
function cfbase(Flag: Boolean; Area: Integer): Integer;

procedure getdatetime(var Stamp: DateTimeRec);
procedure unix2dt(Stamp: LongInt; var DateTime: DateTimeRec);
function caps(S: String): String;
function nsl: LongInt;
procedure update_nodestatus(Node: Integer; Status: astr);
procedure update_node(Node: Integer; RealName, Handle, Location, Status: astr; LogonTime, BpsRate, UserID: LongInt);


procedure sclearwindow;
function getwindysize(WindowType: Word): Word; { $1322 }
procedure remove_port; { $19F4 }
procedure setspeed(Baud: Word); { $1A0A }
function iport: Word; { $1A36 }


function rtime: LongInt;
function runix(Stamp: LongInt): LongInt;
function checkevents(EventType: Char): Integer;
procedure inittrapfile;
function onnode(UserID: LongInt): Integer;

procedure WaitSeconds(T: LongInt);
function ndatefmt(B: Byte): String;
function isupper(C: Char): Boolean;
function mrn(S: String; Width: Integer): String;
function timerange(StartTime, EndTime: Word): String;
function arflags(var Flags: ACRqs): String;
function acflags(var Flags: UFlags): String;
function colorname(Color: Byte): String;
function hexint(Value: Integer): String;
function hexlong(Value: LongInt): String;
procedure avtcolor(B: Byte);
procedure ansiattr(Attr: Byte);
procedure chat;
function checkpw: Boolean;
function localinkey: Char;
procedure SysOpKeys(Key: Char);
function ratiostr(First, Second: LongInt): String;
procedure WriteSysOpLog(S: String);
function recom1(var C: Char): Boolean;
procedure term_ready(Raise: Boolean);
function postratiook(U: UserRec): Boolean;
function dlratiook(U: UserRec): Boolean;
function dlkratiook(U: UserRec): Boolean;
procedure getbufkey(var C: Char);
function inkey: Char;
procedure swac(var Flags: UFlags; Flag: UFlag);
function tacch(Key: Char): UFlag;
function yn(Def: Boolean): Boolean;
procedure skey1(C: Char);
procedure makesem(S: String);
procedure printf1(Dir, Name: astr);
procedure WriteValidationLevel(Level: Char);
procedure update_nodeid(Node: Integer; StatusID: Byte);

implementation

uses
  COMMON1, SysOpLog, BBSUtil, Crt, Fossil, Dos, Events, StrUtil,
  FileCopy, FileTag, CUser, FileQue, Common2;
procedure WaitSeconds(T: LongInt);
var
  Start: LongInt;
begin
  if T = 0 then Exit;
  Start := ltime;
  repeat
  until ltime - Start >= T;
end;

function flock(var F; Start, Count: LongInt): Boolean;
var
  Regs: Registers;
  LastNote, StartTime, Tries: LongInt;
  FR: ^FileRec;
  TimedOut, Locked: Boolean;
begin
  flock := True;
  if ShareInstalled then
  begin
    FR := @F;
    Tries := 0;
    TimedOut := False;
    Regs.AH := $5C;
    Regs.AL := 0;
    Regs.BX := FR^.Handle;
    Regs.CX := Hi(Start);
    Regs.DX := Lo(Start);
    Regs.DI := Hi(Count);
    Regs.SI := Lo(Count);
    StartTime := ltime;
    LastNote := StartTime;
    repeat
      if Tries > 0 then WaitSeconds(lockdelay);
      Intr($21, Regs);
      Locked := (Regs.Flags and 1) = 0;
      if (ltime - LastNote >= locknotify) and not Locked then
      begin
        lprint(LangStr($12) + FR^.Name);
        LastNote := ltime;
      end;
      Inc(Tries);
      if lockretries > 0 then
      begin
        if lockretries <= Tries then TimedOut := True;
      end
      else if ltime - StartTime >= locktimeout then TimedOut := True;
    until TimedOut or Locked;
    flock := Locked;
  end;
end;

procedure funlock(var F; Start, Count: LongInt);
var
  Regs: Registers;
  FR: ^FileRec;
begin
  if not ShareInstalled then Exit;
  FR := @F;
  Regs.AH := $5C;
  Regs.AL := 1;
  Regs.BX := FR^.Handle;
  Regs.CX := Hi(Start);
  Regs.DX := Lo(Start);
  Regs.DI := Hi(Count);
  Regs.SI := Lo(Count);
  Intr($21, Regs);
end;

function ReadBufferedChar(var F: File; var Buffer: BufferedFileRead; var Ch: Char): Boolean;
begin
  if Buffer.Position > Buffer.Count then
  begin
    {$I+} BlockRead(F, Buffer.Data, SizeOf(Buffer.Data), Buffer.Count); {$I-}
    Buffer.Position := 1;
  end;
  Ch := Buffer.Data[Buffer.Position];
  Inc(Buffer.Position);
  ReadBufferedChar := (Buffer.Position <= Buffer.Count) or (Buffer.Count = SizeOf(Buffer.Data));
end;

procedure OpenFile(var F; FMode, RecSize: LongInt);
var
  P: Pointer;
  FR: ^FileRec;
  TR: ^TextRec;
  Tries, Err, LastNote, StartTime: LongInt;
  IsText, Done: Boolean;
begin
  P := @F;
  FR := P;
  TR := P;
  if FMode < 0 then
  begin
    IsText := True;
    FMode := 2;
  end
  else
    IsText := False;
  Done := False;
  StartTime := ltime;
  LastNote := StartTime;
  Tries := 0;
  if ShareInstalled then FileMode := FMode;
  repeat
    if Tries > 0 then WaitSeconds(lockdelay);
    if IsText then Reset(Text(P^))
    else if RecSize > 0 then Reset(File(P^), RecSize)
    else Reset(File(P^), 128);
    Err := InOutRes;
    if (Err = $A2) and ShareInstalled then
    begin
      if ltime - LastNote > locknotify then
      begin
        LastNote := ltime;
        InOutRes := 0;
        if IsText then lprint(LangStr($11) + TR^.Name)
        else lprint(LangStr($11) + FR^.Name);
        InOutRes := Err;
      end
      else
        Err := IOResult;
    end
    else if Err > 0 then
    begin
      Done := True;
      InOutRes := Err;
    end;
    Inc(Tries);
    if lockretries > 0 then
    begin
      if lockretries <= Tries then Done := True;
    end
    else if ltime - StartTime >= locktimeout then Done := True;
  until (Err = 0) or Done;
end;

function dt2unix(Stamp: DateTimeRec): LongInt;
begin
  dt2unix := TIMEJUNK.dt2unix(Stamp);
end;

procedure getdatetime(var Stamp: DateTimeRec);
begin
  TIMEJUNK.GetDateTime(Stamp);
end;

function ltime: LongInt;
begin
  ltime := TIMEJUNK.ltime;
end;

function rtime: LongInt;
begin
  rtime := TIMEJUNK.rtime;
end;

function FormatTimeStamp(Fmt: String; T: LongInt): String;
begin
  FormatTimeStamp := strftimel(Fmt, T);
end;

procedure unix2dt(Stamp: LongInt; var DateTime: DateTimeRec);
begin
  TIMEJUNK.Unix2DT(Stamp, DateTime);
end;

function ndatefmt(B: Byte): String;
begin
  ndatefmt := TIMEJUNK.ndatefmt(B);
end;

function str2ufmt(S: String): String;
begin
  str2ufmt := str2fmt(S, ThisUser.datefmt);
end;

function ufmt2str(S: String): String;
begin
  ufmt2str := fmt2str(S, ThisUser.datefmt);
end;

function unix2ufmt(Stamp: LongInt): String;
begin
  unix2ufmt := unix2fmt(Stamp, ThisUser.datefmt);
end;

function runix(Stamp: LongInt): LongInt;
begin
  runix := TIMEJUNK.runix(Stamp);
end;

function date: String;
begin
  date := stime;
end;

function ctime(T: LongInt): String;
begin
  ctime := TIMEJUNK.ctime(T);
end;

function etime(T: LongInt): String;
begin
  etime := TIMEJUNK.etime(T);
end;

function checkevents(EventType: Char): Integer;
begin
  checkevents := EVENTS.checkevents(EventType);
end;

function nextevent(Chat: Boolean): Integer;
begin
  nextevent := EVENTS.nextevent(Chat);
end;

function eventtime(Index: Integer): LongInt;
begin
  eventtime := EVENTS.eventtime(Index);
end;

function aonoff(B: Boolean; S1, S2: String): String;
begin
  aonoff := BBSUTIL.aonoff(B, S1, S2);
end;

function value(S: String): LongInt;
begin
  value := BBSUTIL.value(S);
end;

function extractword(S: String; Index: Byte): String;
begin
  extractword := BBSUTIL.extractword(S, Index);
end;

function isdigit(C: Char): Boolean;
begin
  isdigit := BBSUTIL.isdigit(C);
end;

function isupper(C: Char): Boolean;
begin
  isupper := BBSUTIL.isupper(C);
end;

function cstrl(L: LongInt): String;
begin
  cstrl := BBSUTIL.cstrl(L);
end;

function zeropad(L: LongInt; N: Integer): String;
begin
  zeropad := BBSUTIL.zeropad(L, N);
end;

function mn(L, Width: LongInt): String;
begin
  mn := BBSUTIL.mn(L, Width);
end;

function mnr(L, W: LongInt): String;
begin
  mnr := BBSUTIL.mnr(L, W);
end;

function mci(S: String): String;
begin
  mci := BBSUTIL.mci(S);
end;

function onoff(Value: Boolean): String;
begin
  onoff := BBSUTIL.onoff(Value);
end;

function colorcode(B: Byte): String;
begin
  colorcode := BBSUTIL.colorcode(B);
end;

function centre(S: String; W: Integer): String;
begin
  centre := BBSUTIL.centre(S, W);
end;

function FormatNumber(L: LongInt; Width: Byte): String;
begin
  FormatNumber := BBSUTIL.FormatNumber(L, Width);
end;

function crc32str(S: String): LongInt;
begin
  crc32str := BBSUTIL.crc32str(S);
end;

function trim(S: String): String;
begin
  trim := BBSUTIL.trim(S);
end;

function stripname(S: String): String;
begin
  stripname := BBSUTIL.stripname(S);
end;

function mln(S: String; Len: Integer): String;
begin
  mln := BBSUTIL.mln(S, Len);
end;

function lenn(S: String): Integer;
begin
  lenn := lennmci(S);
end;

function ltrim(S: String): String;
begin
  ltrim := BBSUTIL.ltrim(S);
end;

function caps(S: String): String;
begin
  caps := BBSUTIL.caps(S);
end;

function sqoutsp(S: String): String;
begin
  sqoutsp := BBSUTIL.sqoutsp(S);
end;

function mrn(S: String; Width: Integer): String;
begin
  mrn := BBSUTIL.mrn(S, Width);
end;

function replicate(S: String; N: Integer): String;
begin
  replicate := BBSUTIL.replicate(S, N);
end;

function rtrim(S: String): String;
begin
  rtrim := BBSUTIL.rtrim(S);
end;

function stripcolor(o: String): String;
begin
  stripcolor := stripmci(o);
end;

function timerange(StartTime, EndTime: Word): String;
begin
  timerange := BBSUTIL.timerange(StartTime, EndTime);
end;

function allcaps(S: String): String;
begin
  allcaps := BBSUTIL.allcaps(S);
end;

function substitute(S, Find, Repl: String): String;
begin
  substitute := BBSUTIL.substitute(S, Find, Repl);
end;

function syn(B: Boolean): String;
begin
  syn := BBSUTIL.syn(B);
end;

function yesno(B: Boolean): String;
begin
  yesno := BBSUTIL.yesno(B);
end;

function verline(Mode: Word): String;
begin
  verline := BBSUTIL.verline(Mode);
end;

function arflags(var Flags: ACRqs): String;
begin
  arflags := BBSUTIL.arflags(Flags);
end;

function acflags(var Flags: UFlags): String;
begin
  acflags := BBSUTIL.acflags(Flags);
end;

function lowcase(S: String): String;
begin
  lowcase := BBSUTIL.lowcase(S);
end;

function colorname(Color: Byte): String;
begin
  colorname := BBSUTIL.colorname(Color);
end;

function cstr(i: LongInt): String;
begin
  cstr := idstr(i);
end;

function hexint(Value: Integer): String;
begin
  hexint := BBSUTIL.hexint(Value);
end;

function hexlong(Value: LongInt): String;
begin
  hexlong := BBSUTIL.hexlong(Value);
end;

procedure setparam(N: Byte; S: String);
begin
  BBSUTIL.setparam(N, S);
end;

procedure clearparams;
begin
  BBSUTIL.clearparams;
end;

procedure avtcolor(B: Byte);
begin
  STRUTIL.avtcolor(B);
end;

procedure cls;
begin
  STRUTIL.cls;
end;

procedure ansiattr(Attr: Byte);
begin
  STRUTIL.ansiattr(Attr);
end;

function okansi: Boolean;
begin
  okansi := STRUTIL.okansi;
end;

function okavatar: Boolean;
begin
  okavatar := STRUTIL.okavatar;
end;

procedure nl;
begin
  STRUTIL.nl;
end;

procedure nlpause;
begin
  STRUTIL.nlpause;
end;

procedure keyprompt(A, B: Byte; S1, S2: String);
begin
  STRUTIL.keyprompt(A, B, S1, S2);
end;

procedure sprompt(S: String);
begin
  STRUTIL.sprompt(S);
end;

procedure sprint(S: String);
begin
  STRUTIL.sprint(S);
end;

procedure print(S: String);
begin
  STRUTIL.print(S);
end;

procedure statline(S: String);
begin
  STRUTIL.statline(S);
end;

procedure lprint(S: String);
begin
  STRUTIL.lprint(S);
end;

procedure lprompt(S: String);
begin
  STRUTIL.lprompt(S);
end;

procedure lprintacr(S: String);
begin
  STRUTIL.lprintacr(S);
end;

procedure lpromptn(N: Word);
begin
  STRUTIL.lpromptn(N);
end;

procedure lprintn(N: Word);
begin
  STRUTIL.lprintn(N);
end;

procedure chat;
begin
  COMMON1.Chat;
end;

function checkpw: Boolean;
begin
  checkpw := COMMON1.checkpw;
end;

function localinkey: Char;
begin
  localinkey := COMMON1.localinkey;
end;

function cmbase(B: Boolean; Area: Integer): Integer;
begin
  cmbase := COMMON1.cmbase(Byte(B), Area);
end;

function cfbase(Flag: Boolean; Area: Integer): Integer;
begin
  cfbase := COMMON1.cfbase(Byte(Flag), Area);
end;

procedure inittrapfile;
begin
  COMMON1.inittrapfile;
end;

procedure newcomptables;
begin
  COMMON1.newcomptables;
end;

procedure WriteConsoleText(S: String);
begin
  commandline(S);
end;

function getwindysize(WindowType: Word): Word;
begin
  getwindysize := COMMON2.getwindysize(WindowType);
end;

procedure schangewindow(Show: Boolean; WindowType: Integer);
begin
  COMMON2.schangewindow(Show, WindowType);
end;

procedure sclearwindow;
begin
  COMMON2.sclearwindow;
end;

procedure SysOpKeys(Key: Char);
begin
  COMMON2.SysOpKeys(Key);
end;

function ratiostr(First, Second: LongInt): String;
begin
  ratiostr := COMMON2.ratiostr(First, Second);
end;

procedure tleft;
begin
  COMMON2.tleft;
end;

procedure topscr;
begin
  COMMON2.topscr;
end;

procedure WriteSysOpLog(S: String);
begin
  SYSOPLOG.WriteSysOpLog(S);
end;

procedure OpenSysOpLog;
begin
  SYSOPLOG.OpenSysOpLog;
end;

function str2unix(DateText: String): LongInt;
var
  DT: DateTimeRec;
begin
  DT.Month := value(Copy(DateText, 1, 2));
  DT.Day := value(Copy(DateText, 4, 2));
  DT.Year := value(Copy(DateText, 7, 2)) + 1900;
  DT.Sec := 0;
  DT.Sec100 := 0;
  DT.Min := 0;
  DT.Hour := 0;
  DT.Dow := 7;
  str2unix := dt2unix(DT);
end;

function intime(t, t1, t2: LongInt): Boolean;
begin
  intime := True;
  t := (t mod 86400) div 60;
  t2 := t2 mod 1440;
  if t1 <> t2 then
    if t2 > t1 then
    begin
      if (t < t1) or (t > t2) then intime := False;
    end
    else
      if (t > t2) and (t < t1) then intime := False;
end;

function nsl: LongInt;
var
  Elapsed: LongInt;
begin
  if (not inwfcmenu) or useron then
  begin
    Elapsed := ltime - timeon;
    nsl := LongInt(ThisUser.TLToday) * 60 + extratime + FreeTime -
      (Elapsed + choptime);
  end
  else
    nsl := 3600;
end;

procedure changeboard(Area: Word);
var
  Saved: Integer;
  Ok: Boolean;
begin
  Ok := False;
  if (Area >= 0) and (Area < numboards) then
  begin
    Saved := board;
    loadboard(Area);
    if mbaseac(Area) then Ok := True;
    if CurrentMsgArea.FileName = '' then Ok := False;
    if Ok then ThisUser.lastmsg := board
    else loadboard(Saved);
  end;
end;

{$I+}
procedure loadboard(N: Integer);
var
  I: Integer;
begin
  OpenFile(MsgAreaFile, $40, SizeOf(MAreaRec));
  numboards := FileSize(MsgAreaFile);
  if numboards > 0 then
  begin
    if (N < 0) or (N >= numboards) then N := 0;
    Seek(MsgAreaFile, N);
    Read(MsgAreaFile, CurrentMsgArea);
    if CurrentMsgArea.FileName = '' then
    begin
      Seek(MsgAreaFile, board);
      Read(MsgAreaFile, CurrentMsgArea);
    end
    else
      board := N;
  end;
  Close(MsgAreaFile);
  curmsg := -1;
end;
{$I-}

function mbaseac(Area: Integer): Boolean;
begin
  mbaseac := False;
  if (Area >= 0) and (Area < numboards) then
    mbaseac := aacs(CurrentMsgArea.ReadACS);
end;

procedure changefileboard(Area: Word);
var
  Saved: Integer;
  Ok: Boolean;
begin
  Ok := False;
  if (Area >= 0) and (Area < maxulb) then
  begin
    Saved := CurrentFileAreaNum;
    loadfileboard(Area);
    if fbaseac(Area) then Ok := True;
    if CurrentFileArea.FileName = '' then Ok := False;
    if Ok then ThisUser.lastfile := CurrentFileAreaNum
    else loadfileboard(Saved);
  end;
end;

{$I+}
procedure loadfileboard(Area: Integer);
var
  I: Integer;
begin
  OpenFile(FileAreaFile, $40, SizeOf(FAreaRec));
  maxulb := FileSize(FileAreaFile);
  if maxulb > 0 then
  begin
    if (Area < 0) or (Area >= maxulb) then Area := 0;
    Seek(FileAreaFile, Area);
    Read(FileAreaFile, CurrentFileArea);
    if CurrentFileArea.FileName = '' then
    begin
      Seek(FileAreaFile, CurrentFileAreaNum);
      Read(FileAreaFile, CurrentFileArea);
    end
    else
      CurrentFileAreaNum := Area;
  end;
  Close(FileAreaFile);
end;
{$I-}

function fbaseac(Area: Integer): Boolean;
begin
  fbaseac := False;
  if (Area >= 0) and (Area < maxulb) then
    fbaseac := aacs(CurrentFileArea.ListACS);
end;

function cso: Boolean;
begin
  cso := so or aacs(Config.CSop);
end;

function so: Boolean;
begin
  so := aacs(Config.Sop);
end;

function freek(Drive: Integer): LongInt;
begin
  freek := DiskFree(Drive) div 1024;
end;

procedure checkhangup;
begin
  if not Com_Carrier then
    if (not HangUp) and outcom then
    begin
      HangUp := True;
      next := True;
    end;
end;

procedure remove_port;
begin
  if not localioonly then
  begin
    Com_Flush_Tx;
    DeInitFossil;
  end;
end;

procedure setspeed(Baud: Word);
begin
  if not localioonly then
  begin
    if Modem.LockedBaud > 0 then Baud := Modem.LockedBaud;
    Com_Set_Speed(Baud);
  end;
end;

function iport: Word;
var
  Status: Word;
begin
  Status := 0;
  if not localioonly then
  begin
    if FossilActive then DeInitFossil;
    Status := InitFossil(Modem.ComPort);
    setspeed(Modem.WaitBaud);
    Com_Set_Flow(xonxoff in Modem.Flags, ctsrts in Modem.Flags);
  end;
  iport := Status;
end;

procedure sendcom1(C: Char);
begin
  if not localioonly then Com_Tx(C);
end;

function recom1(var C: Char): Boolean;
begin
  C := #0;
  if localioonly then recom1 := True
  else if not Com_Rx_Empty then
  begin
    C := Com_Rx;
    recom1 := True;
  end
  else
    recom1 := False;
end;

procedure term_ready(Raise: Boolean);
begin
  if not localioonly then
    if Raise then Com_Raise_DTR
    else Com_Lower_DTR;
end;

function cinkey: Char;
var
  C: Char;
begin
  if recom1(C) then cinkey := C
  else cinkey := #0;
end;

function postratiook(U: UserRec): Boolean;
begin
  if fnopostratio in U.AC then postratiook := True
  else if Config.PostRatio[U.SL] > U.TotalCalls then postratiook := True
  else if U.PubPost = 0 then postratiook := False
  else if U.TotalCalls / U.PubPost > Config.PostRatio[U.SL] then postratiook := False
  else postratiook := True;
end;

function dlratiook(U: UserRec): Boolean;
begin
  if fnodlratio in U.AC then dlratiook := True
  else if Config.DLRatio[U.SL] > U.Downloads then dlratiook := True
  else if U.Uploads = 0 then dlratiook := False
  else if U.Downloads / U.Uploads > Config.DLRatio[U.SL] then dlratiook := False
  else dlratiook := True;
end;

function dlkratiook(U: UserRec): Boolean;
begin
  if fnodlratio in U.AC then dlkratiook := True
  else if Config.DLKRatio[U.SL] > U.DK then dlkratiook := True
  else if U.UK = 0 then dlkratiook := False
  else if U.DK / U.UK > Config.DLKRatio[U.SL] then dlkratiook := False
  else dlkratiook := True;
end;

function sysop: Boolean;
var
  Ev: Integer;
  Ok: Boolean;
  KbdFlags: Byte absolute $0000:$0417;
begin
  Ok := True;
  Ev := checkevents('C');
  if Ev = -1 then
    if KbdFlags and $10 = 0 then Ok := False;
  if rchat in ThisUser.AC then Ok := False;
  sysop := Ok;
end;

function audiohours: Boolean;
begin
  audiohours := intime(ltime, Config.AudioLowTime, Config.AudioHiTime);
end;

procedure sl1(S: String);
begin
  WriteSysOpLog(S);
end;

procedure syslog(S: String);
begin
  WriteSysOpLog('   ' + S);
end;

procedure lcolor(B: Byte);
begin
  if not Config.MonoScreen then TextAttr := B;
end;

procedure pr1(S: String);
var
  I: Integer;
begin
  for I := 1 to Length(S) do sendcom1(S[I]);
end;

procedure setc(C: Byte);
begin
  if C <> curco then
    if okansi or okavatar then
    begin
      if wantout then lcolor(C);
      if outcom then
        if okavatar then avtcolor(C)
        else ansiattr(C);
    end;
  curco := C;
end;

function ScriptInputIdle: Boolean;
var
  Idle: Boolean;
begin
  Idle := not KeyPressed;
  if RemoteSession and Idle then Idle := Com_Rx_Empty;
  if HangUp then
  begin
    Com_Flush_Rx;
    Idle := True;
  end;
  ScriptInputIdle := Idle;
end;

procedure getbufkey(var C: Char);
begin
  C := buf[1];
  buf := Copy(buf, 2, 254);
end;

function inkey: Char;
var
  C: Char;
begin
  C := #0;
  inkey := #0;
  checkhangup;
  if KeyPressed then
  begin
    C := ReadKey;
    if (C = #0) and localkeys and KeyPressed then
    begin
      C := ReadKey;
      SysOpKeys(C);
      if C = '.' then C := #1 else C := #0;
      if buf <> '' then getbufkey(C);
    end;
  end
  else if buf <> '' then getbufkey(C)
  else if RemoteSession then C := cinkey
  else GiveTimeSlice;
  inkey := C;
end;

{$I+}
procedure outchar(C: Char);
var
  I: Integer;
begin
  if C = #29 then Exit;
  if (C <> #10) and (C <> #12) then
    if not ((C = #7) and RemoteSession) then
      if (C <> #0) and wantout then Write(C);
  if outcom then sendcom1(C);
  if C < ' ' then
    case C of
      #7: if outcom then
            for I := 1 to 4 do sendcom1(#0);
      #10: begin
             if wantout then Write(#10);
             Inc(pap);
           end;
      #12: begin
             if wantout then ClrScr;
             lil := 0;
           end;
    end;
end;
{$I-}

procedure getkey(var C: Char);
var
  Now, Elapsed: LongInt;
  Beep: Integer;
  D1, D2, D3: Char;
  Warned, Flag2: Boolean;
begin
  lil := 0;
  if buf <> '' then getbufkey(C)
  else if not ScriptInputIdle then
  begin
    if inchat then C := localinkey
    else C := inkey;
  end
  else
  begin
    LastShellReturn := ltime;
    Flag2 := False;
    Warned := False;
    C := #0;
    if alert in ThisUser.Status then Beep := 1 else Beep := 0;
    while (C = #0) and not HangUp do
    begin
      if Beep <> 0 then
      begin
        if audiohours then
          case Beep of
            1: begin Sound(1000); Delay(35); end;
            2: begin Sound(1500); Delay(40); end;
            3: begin Sound(1900); Delay(45); end;
            4: begin Sound(2300); Delay(50); end;
            5: begin Sound(3400); Delay(55); end;
          end;
        Beep := Beep mod 5 + 1;
      end;
      if inchat then C := localinkey
      else C := inkey;
      Now := ltime;
      Elapsed := Now - LastShellReturn;
      if (spd <> 'KB') or Config.LocalTimeout then
      begin
        if (Config.Timeout <> 0) and (Config.Timeout * 60 < Elapsed) and (C = #0) then
        begin
          lprintn($12D);
          HangUp := True;
          syslog('`0C!*!*! Time-out at ' + ctime(ltime) + ' !*!*!`07');
        end;
        if (Config.TimeoutBell <> 0) and (Config.TimeoutBell * 60 < Elapsed) and not Warned and (C = #0) then
        begin
          Warned := True;
          outchar(#7);
          Delay(100);
          outchar(#7);
        end;
      end;
      if (nsl <= 0) and timecheck then
      begin
        lprintn($12E);
        HangUp := True;
      end;
      checkhangup;
    end;
    NoSound;
  end;
  if C < ' ' then skey1(C);
end;

procedure swac(var Flags: UFlags; Flag: UFlag);
begin
  if Flag in Flags then Exclude(Flags, Flag)
  else Include(Flags, Flag);
end;

function tacch(Key: Char): UFlag;
begin
  case Key of
    'L': tacch := rlogon;
    'C': tacch := rchat;
    'F': tacch := rnetmaildel;
    'A': tacch := ramsg;
    '*': tacch := rpostan;
    'E': tacch := rpostpvt;
    'N': tacch := rpostnet;
    'P': tacch := rpost;
    'K': tacch := rvoting;
    'M': tacch := rmsg;
    'G': tacch := rpostecho;
    '1': tacch := fnodlratio;
    '2': tacch := fnopostratio;
    '3': tacch := fnofilepts;
    '4': tacch := fnodeletion;
    '5': tacch := fnodailyratio;
    '6': tacch := fnodltime;
    '7': tacch := fnopwchange;
    '8': tacch := ftimepercall;
  end;
end;

procedure acch(Key: Char; var Flags: UFlags);
begin
  swac(Flags, tacch(Key));
end;

function yn(Def: Boolean): Boolean;
var
  C: Char;
begin
  if not HangUp then
  begin
    repeat
      getkey(C);
      C := UpCase(C);
    until (C in [LangChar(3, 1), LangChar(3, 2), #13, #14]) or HangUp;
    if (LangChar(3, 2) <> C) and Def then C := LangChar(3, 1);
    Def := LangChar(3, 1) = C;
    lprint(syn(Def));
  end;
  if HangUp then Def := False;
  yn := Def;
end;

function pynq(S: String; Def: Boolean): Boolean;
var
  Opts: String[2];
begin
  Opts := allcaps(LangStr(3));
  if Def then Opts[2] := tolower(Opts[2])
  else Opts[1] := tolower(Opts[1]);
  setparam(11, Opts);
  setparam(12, syn(Def));
  lprompt(S);
  pynq := yn(Def);
end;

{$I+}
procedure onek(var C: Char; S: String);
var
  T: String;
begin
  repeat
    getkey(C);
    C := UpCase(C);
  until (Pos(C, S) > 0) or HangUp;
  if HangUp then C := S[1];
  if C in [^M, ' '..#255] then
  begin
    outchar(C);
    if trapping then Write(trapfile, C);
  end;
  if onekcr <> 0 then nl;
  onekcr := 1;
end;
{$I-}

procedure wkey;
var
  C: Char;
  SavedLil: Integer;
begin
  if ScriptInputIdle then Exit;
  if abort or HangUp then Exit;
  SavedLil := lil;
  getkey(C);
  case UpCase(C) of
    ' ', ^C, ^X, ^K: abort := True;
    ^S: getkey(C);
  end;
  lil := SavedLil;
  if inhelp then
    if Pos(',' + UpCase(C), ',' + FirstMenuCommands) > 0 then
    begin
      abort := True;
      Com_Purge_Tx;
      buf := buf + C;
      Exit;
    end;
  if not keepabort then abort := False;
  if abort then
  begin
    nl;
    lprintn($12C);
  end;
end;

procedure pfl(FN: astr);
var
  F: File;
  Ext: String[4];
  Carry: String[60];
  Line: String;
  N: Integer;
  Ch: Char;
  SavedPause: Byte;
  HadCR, SavedKeep: Boolean;
  Buf: BufferedFileRead;
begin
  setc(7);
  ChatEcho := True;
  SavedKeep := keepabort;
  keepabort := True;
  abort := False;
  SavedPause := pausemode;
  Carry := '';
  Buf.Count := 1;
  Buf.Position := 2;
  Ext := allcaps(Copy(FN, Length(FN) - 3, 4));
  if (Ext = '.RIP') or (Ext = '.ANS') or (Ext = '.AVT') then pausemode := 0
  else pausemode := 3;
  if nextpause <> $FF then pausemode := nextpause;
  PrintfOk := False;
  if not HangUp then
  begin
    Assign(F, sqoutsp(FN));
    OpenFile(F, $40, 1);
    if IOResult <> 0 then PrintfOk := True
    else
    begin
      abort := False;
      while (Buf.Count <> 0) and not abort and not HangUp do
      begin
        N := 0;
        if Carry <> '' then
        begin
          Line := Carry;
          N := Length(Carry);
          Carry := '';
        end;
        while ReadBufferedChar(F, Buf, Ch) do
        begin
          if Ch <> #10 then
          begin
            Inc(N);
            Line[N] := Ch;
          end;
          if (Ch = #13) or (N = 255) or HangUp then Break;
        end;
        Line[0] := Chr(N);
        HadCR := False;
        if (Line[N] = #13) or (Line[N] = #26) then
        begin
          if Line[N] = #13 then HadCR := True;
          Delete(Line, Length(Line), 1);
          Dec(N);
        end;
        if N = 255 then
        begin
          while (N > 200) and (Line[N] <> #27) and (Line[N] <> #22) do Dec(N);
          if N > 200 then
          begin
            Carry := Copy(Line, N, 255);
            Line[0] := Chr(N - 1);
          end;
        end;
        sprompt(mci(Line));
        if HadCR then nl;
        wkey;
      end;
      {$I+} Close(F); {$I-}
    end;
  end;
  keepabort := SavedKeep;
  ChatEcho := False;
  pausemode := SavedPause;
  nextpause := $FF;
  curco := 0;
  setc(7);
end;

function exist(FN: astr): Boolean;
var
  SR: SearchRec;
begin
  FindFirst(sqoutsp(FN), $3F, SR);
  exist := DosError = 0;
end;

{$I+}
procedure makesem(S: String);
var
  F: File;
begin
  Assign(F, Config.Semaphore + S);
  Rewrite(F, 128);
  Close(F);
end;
{$I-}

procedure movefile1(SourceName, TargetName: String);
var
  Ok, NoSpace: Boolean;
begin
  clearparams;
  setparam(1, TargetName);
  Ok := True;
  if not exist(SourceName) then Ok := False
  else if exist(TargetName) then
    if not pynq(LangStr($5E), True) then Ok := False;
  if Ok then
  begin
    kill(TargetName);
    MoveFile(Ok, NoSpace, False, SourceName, TargetName);
  end;
end;

procedure kill(FN: String);
var
  F: File;
begin
  if exist(FN) then
  begin
    Assign(F, FN);
    SetFAttr(F, 0);
    Erase(F);
  end;
end;

procedure printfile(Path: astr);
var
  Alt: astr;
  Year, Month, Day, DOW: Word;
  N, I: Integer;
begin
  Path := allcaps(Path);
  if exist(Copy(Path, 1, Length(Path) - 1) + '1') then
    repeat
      N := Random(10);
      if N <> 0 then Path := Copy(Path, 1, Length(Path) - 1) + cstrl(N);
    until exist(Path);
  GetDate(Year, Month, Day, DOW);
  Alt := Path;
  Alt[Length(Alt) - 1] := Chr(DOW + 48);
  if exist(Alt) then Path := Alt;
  pfl(Path);
end;

procedure printf1(Dir, Name: astr);
begin
  if Pos('.', Name) <> 0 then printfile(Dir + Name)
  else
    case ThisUser.UGraphics of
      0: if exist(Dir + Name + '.msg') then printfile(Dir + Name + '.msg');
      1: begin
           if exist(Dir + Name + '.ans') then printfile(Dir + Name + '.ans');
           if exist(Dir + Name + '.msg') and PrintfOk then printfile(Dir + Name + '.msg');
         end;
      2: begin
           if exist(Dir + Name + '.avt') then printfile(Dir + Name + '.avt');
           if (ThisUser.Fallback = 1) and PrintfOk and exist(Dir + Name + '.ans') then
             printfile(Dir + Name + '.ans');
           if exist(Dir + Name + '.msg') and PrintfOk then printfile(Dir + Name + '.msg');
         end;
      3: begin
           if exist(Dir + Name + '.rip') then printfile(Dir + Name + '.rip');
           if (ThisUser.Fallback = 1) and PrintfOk and exist(Dir + Name + '.ans') then
             printfile(Dir + Name + '.ans');
           if (ThisUser.Fallback = 2) and PrintfOk and exist(Dir + Name + '.avt') then
             printfile(Dir + Name + '.avt');
           if exist(Dir + Name + '.msg') and PrintfOk then printfile(Dir + Name + '.msg');
         end;
    end;
end;

procedure printf(FN: astr);
var
  Dir: String[127];
  Name: String[12];
  Ext: ExtStr;
  Unused: LongInt;
begin
  PrintfOk := True;
  FN := sqoutsp(FN);
  if FN = '' then Exit;
  FSplit(FN, Dir, Name, Ext);
  if Dir <> '' then printf1('', FN)
  else if CurLanguage.TextPath <> '' then
  begin
    printf1(CurLanguage.TextPath, FN);
    if PrintfOk then
      if CurLanguage.CheckText then printf1(Config.TextPath, FN);
  end
  else
    printf1(Config.TextPath, FN);
end;

procedure skey1(C: Char);
var
  SavedLines: Integer;
  SavedAttr: Byte;
begin
  case C of
    #4, #5, #6, #18:
      if macok then buf := buf + Macros.SMacro[Pos(C, #4#5#6#18)];
    #20:
      begin
        SavedAttr := TextAttr;
        SavedLines := pap;
        lprintn($12F);
        if useron then lprintn($130);
        nl;
        pap := SavedLines;
        TextAttr := SavedAttr;
      end;
    #127: C := #8;
  end;
end;


function aacs1(U: UserRec; S: String; Level: Byte): Boolean; { $3FF5 }
var
  Tok: String[120];
  A, Z, I, J: Integer;
  C, C1, C2: Char;
  Res: Boolean;

  procedure GetToken;
  begin
    Tok := C;
    A := I;
    if (I <> 1) and (S[I - 1] = '!') then
    begin
      Tok := '!' + Tok;
      Dec(A);
    end;
    if C = '#' then
    begin
      Tok := Tok + S[I + 1];
      Inc(I);
      if Tok[I] = '"' then
      begin
        J := I + 1;
        repeat
          if S[I] <> '"' then
          begin
            Tok := Tok + S[I];
            Inc(I);
          end;
        until (Length(S) < I) or (S[I] = '"');
        if S[I] <> '"' then Tok := '#';
      end
      else
        Tok := '#';
    end
    else if C in ['@', 'C', 'E'..'G', 'R', 'V', 'X'] then
    begin
      Tok := Tok + S[I + 1];
      Inc(I);
    end
    else if C = 'I' then
    begin
      Tok := Tok + Copy(S, I + 1, 7);
      Inc(I, Length(S));
    end
    else
    begin
      J := I + 1;
      repeat
        if isdigit(S[J]) then
        begin
          Tok := Tok + S[J];
          Inc(J);
        end;
      until (Length(S) < J) or (not isdigit(S[J]));
      I := J - 1;
    end;
    Z := I;
  end;

  function EvalToken(T: String): Boolean;
  var
    Arg: String;
    Year, Month, Day, DoW, Hour, Min, Sec, Sec100: Word;
    L: LongInt;
    N: Integer;
    Pos: Boolean;
    R: Boolean;
  begin
    Pos := T[1] <> '!';
    if not Pos then T := Copy(T, 2, Length(T) - 1);
    Arg := Copy(T, 2, Length(T) - 1);
    N := value(Arg);
    case T[1] of
      '@': R := Arg[1] <> '@';
      '#': if UpCase(Arg[1]) = 'C' then
             R := System.Pos(Copy(Arg, 2, Length(Arg)), allcaps(U.Comment)) > 0
           else
             R := False;
      'A': R := ageuser(U.BirthDate) >= N;
      'B': R := (value(spd) >= value(Arg + '00')) or (spd = 'KB');
      'C': begin
             Arg[1] := UpCase(Arg[1]);
             if ScanAreaLoad then
               if qwkscan then
                 if (Arg[1] >= '@') and (Arg[1] <= 'Z') then
                   R := aacs1(U, Groups[Arg[1]].ACS, Level + 1)
                 else
                   R := False
               else
                 R := True
             else
               R := Arg[1] = curconf;
           end;
      'E': R := UpCase(Arg[1]) in U.AFlags1;
      'F': R := UpCase(Arg[1]) in U.AFlags2;
      'G': R := UpCase(Arg[1]) = U.Gender;
      'H': begin
             GetTime(Hour, Min, Sec, Sec100);
             R := Hour = N;
           end;
      'I': R := Arg = cstr(ThisUser.userID);
      'J': R := N = board;
      'K': R := CurrentFileAreaNum = N;
      'L': R := U.TotalCalls >= N;
      'M': R := U.PubPost >= N;
      'N': R := NodeNumber = N;
      'O': begin
             L := ltime - timeon;
             R := N <= L div 60;
           end;
      'P': R := N <= U.FilePoints;
      'R': R := tacch(UpCase(Arg[1])) in U.AC;
      'S': R := (U.SL >= N) or ((N <= 255) and TemporarySysOp);
      'T': R := N <= nsl div 60;
      'V': case UpCase(Arg[1]) of
             'K': R := dlkratiook(U);
             'P': R := postratiook(U);
             'U': R := dlratiook(U);
           end;
      'W': begin
             GetDate(Year, Month, Day, DoW);
             R := Ord(Arg[1]) - 48 = DoW;
           end;
      'X': case UpCase(Arg[1]) of
             'A': R := (U.UGraphics = 1) or (U.Fallback = 1);
             'I': R := FLInput in U.Flags;
             'C': R := sysop;
             'E': R := TransferRateBoost;
             'F': if Level = 1 then
                    R := aacs1(U, CurrentFileArea.SysOpACS, Level + 1)
                  else
                    R := False;
             'L': R := spd = 'KB';
             'M': if Level = 1 then
                    R := aacs1(U, CurrentMsgArea.SysOpACS, Level + 1)
                  else
                    R := False;
             'N': R := RegisteringUser;
             'P': R := Pause in U.Flags;
             'Q': R := DownloadCount > 0;
             'R': R := U.UGraphics = 3;
             'S': if Level = 1 then
                    R := aacs1(U, Config.SOP, Level + 1)
                  else
                    R := False;
             'T': R := U.UGraphics = 0;
             'V': R := (U.UGraphics = 2) or (U.Fallback = 2);
             'W': R := inwfcmenu;
             'X': R := not (Novice in U.Flags);
           else
             R := False;
           end;
      'Y': R := N <= (ltime mod 86400) div 60;
    end;
    if not Pos then R := not R;
    EvalToken := R;
  end;

begin
  S := allcaps(S);
  I := 0;
  while Length(S) > I do
  begin
    Inc(I);
    C := S[I];
    if (isupper(C) or (C = '@')) and (Length(S) <> I) then
    begin
      GetToken;
      Res := EvalToken(Tok);
      J := Length(Tok) - 1;
      Delete(S, A, J);
      if Res then S[A] := '^' else S[A] := '%';
      Dec(I, J);
    end;
  end;
  S := '(' + S + ')';
  while Pos('&', S) <> 0 do Delete(S, Pos('&', S), 1);
  while Pos('^^', S) <> 0 do Delete(S, Pos('^^', S), 1);
  while Pos('(', S) <> 0 do
  begin
    I := 1;
    while (S[I] <> ')') and (Length(S) >= I) do
    begin
      if S[I] = '(' then A := I;
      Inc(I);
    end;
    Z := I;
    Tok := Copy(S, A + 1, Z - A - 1);
    J := Pos('|', Tok);
    while J <> 0 do
    begin
      I := J - 1;
      C1 := Tok[I];
      C2 := Tok[J + 1];
      if ((C1 = '%') or (C1 = '^')) and ((C2 = '%') or (C2 = '^')) then
      begin
        if (C1 = '^') or (C2 = '^') then Tok[I] := '^' else Tok[I] := '%';
        Delete(Tok, J, 2);
      end
      else
        Delete(Tok, J, 1);
      J := Pos('|', Tok);
    end;
    while Pos('%%', Tok) <> 0 do Delete(Tok, Pos('%%', Tok), 1);
    while Pos('^^', Tok) <> 0 do Delete(Tok, Pos('^^', Tok), 1);
    while Pos('%^', Tok) <> 0 do Delete(Tok, Pos('%^', Tok) + 1, 1);
    while Pos('^%', Tok) <> 0 do Delete(Tok, Pos('^%', Tok), 1);
    Delete(S, A, Z - A + 1);
    Insert(Tok, S, A);
  end;
  aacs1 := Pos('%', S) = 0;
end;

function aacs(S: String): Boolean;
begin
  aacs := aacs1(ThisUser, S, 1);
end;

procedure pausescr;
begin
  lil := 0;
  case pausemode of
    0: ;
    1: waitkey;
    2: fileprompt;
    3: moreprompt;
  end;
end;

{$I+}
function ReadSystemSettings: Boolean;
var
  Unused, Locked: Boolean;
begin
  OpenFile(SystemFile, $42, SizeOf(SystemRec));
  Locked := flock(SystemFile, 0, SizeOf(SystemRec));
  if Locked then Read(SystemFile, SystemSettings)
  else Close(SystemFile);
  ReadSystemSettings := Locked;
end;

procedure WriteSystemSettings;
begin
  Seek(SystemFile, 0);
  Write(SystemFile, SystemSettings);
  funlock(SystemFile, 0, SizeOf(SystemRec));
  Close(SystemFile);
end;
{$I-}

procedure ReadValidationLevel(Level: Char);
var
  Index: Byte;
begin
  OpenFile(LevelFile, $40, SizeOf(LevelsRec));
  CurrentLevelCode := Level;
  Index := Pos(Level, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  if Index > 0 then Index := Index - 1;
  {$I+}
  Seek(LevelFile, Index);
  Read(LevelFile, CurrentLevel);
  Close(LevelFile);
  {$I-}
end;

procedure WriteValidationLevel(Level: Char);
var
  Index: Byte;
begin
  OpenFile(LevelFile, $41, SizeOf(LevelsRec));
  Index := Pos(Level, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  if Index > 0 then Index := Index - 1;
  {$I+}
  Seek(LevelFile, Index);
  Write(LevelFile, CurrentLevel);
  Close(LevelFile);
  {$I-}
end;

function LangStr(N: Word): String;
var
  S: String;
begin
  S := '';
  if (N > 0) and (N <= $800) then
    if LangIndex[N + 1] <> LangIndex[N] then
    begin
      Move(LangText^[LangIndex[N]], S[1], LangIndex[N + 1] - LangIndex[N]);
      S[0] := Chr(LangIndex[N + 1] - LangIndex[N]);
    end;
  LangStr := S;
end;

function LangChar(N, I: Word): Char;
var
  C: Char;
begin
  C := #255;
  if (N > 0) and (N <= $800) then
    if LangIndex[N + 1] <> LangIndex[N] then
      C := LangText^[LangIndex[N] + I - 1];
  LangChar := UpCase(C);
end;

procedure update_nodeid(Node: Integer; StatusID: Byte);
begin
  if Node <> 0 then
  begin
    OpenFile(NodeFile, $42, SizeOf(NodesRec));
    {$I+}
    Seek(NodeFile, Node - 1);
    Read(NodeFile, NodeData);
    NodeData.StatusID := StatusID;
    Seek(NodeFile, Node - 1);
    Write(NodeFile, NodeData);
    Close(NodeFile);
    {$I-}
  end;
end;

procedure update_node(Node: Integer; RealName, Handle, Location, Status: astr; LogonTime, BpsRate, UserID: LongInt);
begin
  if Node <> 0 then
  begin
    OpenFile(NodeFile, $42, SizeOf(NodesRec));
    {$I+}
    Seek(NodeFile, Node - 1);
    Read(NodeFile, NodeData);
    NodeData.RealName := RealName;
    NodeData.Handle := Handle;
    if LogonTime <> 0 then NodeData.LogonTime := LogonTime;
    if BpsRate <> -1 then NodeData.BpsRate := BpsRate;
    NodeData.Location := Location;
    NodeData.Status := Status;
    NodeData.UserID := UserID;
    Seek(NodeFile, Node - 1);
    Write(NodeFile, NodeData);
    Close(NodeFile);
    {$I-}
  end;
end;

function onnode(UserID: LongInt): Integer;
var
  I: Integer;
  N: NodesRec;
begin
  OpenFile(NodeFile, $40, SizeOf(NodesRec));
  {$I+}
  I := -1;
  while (not Eof(NodeFile)) and (I = -1) and (UserID <> 0) do
  begin
    Read(NodeFile, N);
    if N.Active and (N.StatusID = 3) and (N.UserID = UserID) then
      I := FilePos(NodeFile);
  end;
  Close(NodeFile);
  {$I-}
  onnode := I;
end;

{$I+}
procedure update_nodestatus(Node: Integer; Status: astr);
begin
  if Node = 0 then Exit;
  OpenFile(NodeFile, $42, SizeOf(NodesRec));
  Seek(NodeFile, Node - 1);
  Read(NodeFile, NodeData);
  NodeData.Status := Status;
  Seek(NodeFile, Node - 1);
  Write(NodeFile, NodeData);
  Close(NodeFile);
end;
{$I-}

procedure screendump(var F: Text);
var
  X, Y: Integer;
  S: String;
  C: Char;
  Ch, Attr: Byte;
begin
  {$I+}
  WriteLn(F, '®®®®®®®®®®®®®®®®®®®®®®®®®®®® <®- Screen Image: -¯> ¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯');
  if Mem[0:$449] = 7 then
    VideoSeg := $B000
  else
    VideoSeg := $B800;
  for Y := 1 to ScreenRows do
  begin
    S := '';
    for X := 1 to 80 do
    begin
      if not DirectVideo then
      begin
        BiosReadChar(X, Y, Ch, Attr);
        C := Chr(Ch);
      end
      else
        C := Chr(Mem[VideoSeg:(Y - 1) * 160 + (X - 1) * 2]);
      if C = #0 then C := ' ';
      if (WhereX = X) and (WhereY = Y) then C := #178;
      if (X <> 80) or ((X = 80) and (C <> ' ')) then S := S + C;
    end;
    WriteLn(F, rtrim(S));
  end;
  WriteLn(F, '®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®®*¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯¯');
  {$I-}
end;

end.
