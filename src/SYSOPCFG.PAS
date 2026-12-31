unit SYSOPCFG;

{ External interfaces verified at the SYSOP2 call sites. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

type
  AreaEditorText = String[120];

function InactivityMinutes(Value: LongInt): String;
function DropFileDescription(Format: Byte): String;

procedure pogenvar;
procedure pochat;
procedure powfc;
procedure poutil;
procedure EditFileAccess;
procedure pofilesconfig;
procedure pohardware;
procedure pologin;
function ModemFlowDescription: String;
function ModemCommandDescription(Command: AreaEditorText): AreaEditorText;
function ModemDelayDescription(Tenths: Byte): String;
procedure EditModemCommand(var Command: String; Caption: String; MaxLength: Integer);
procedure EditModemResultCodes;
procedure ExportModemDefinition;
procedure ImportModemDefinition;
procedure EditModemDefinitions;
procedure pomodem(FromWFC: Boolean);
procedure EditNetworkAddresses;
procedure EditMessageDefaults;
procedure EditMessageAccess;
procedure pofido;
procedure ponewauto;
procedure poqwk;
procedure pofile;
procedure EditValidationLevel(Level: Char);
procedure poslsettings;
procedure pomacros;

implementation

uses
  SYSOP8, Crt, Common, Common1, Common3, DefImprt, DosFile, Groups,
  Logon2, MsgCtrl, Sysop3, Sysop21;

const
  LockPortPrompt = '`09Lock port at (`0BA`09)Disabled (`0BB`09)9600 (`0BC`09)19200 (`0BD`09)38400' +
    ' (`0BE`09)57600 (`0BF`09)115200 ? : `0B';
  DosNameChars = ['!', '#'..'&', '('..')', '-', '0'..'9',
    '@'..'Z', '^'..'_', '{', '}'..'~'];
  SysOpLogModes: array[0..2] of String[12] = ('File', 'Printer', 'File/Printer');
  ChatCaptureModes: array[0..1] of String[12] = ('User setting', 'Global');
  WFCColorKeys: String[10] = 'ABCFEGHIJD';
  SwapModeLabels: array[0..2] of String[4] = ('Disk', 'EMS', 'XMS');
  DownloadCheckLabels: array[0..2] of String[11] = ('None', 'UL/DL ratio', 'File points');
  GIFSpecLabels: array[0..1] of String[9] = ('Last line', 'Before');
  UploadTestLabels: array[0..2] of String[16] = ('None', 'File Integrity', 'Upload Processor');
  ScreenSizeLabels: array[0..3] of String[21] =
    ('Default (current)', '25 lines', '28 lines (VGA)', '43/50 lines (EGA/VGA)');
  CountryPrompts: array[0..3] of String[6] = ('Ask', 'United', 'Canada', 'Intern');
  MacroKeys: String[10] = '1234567890';
  SysopCfgReserved0740: array[0..243] of Byte = (
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0);

var
  DoorBatchName: String[150] absolute doorbatch;  { Door batch name in SYSOPCFG }

{ Determine the idle limit in minutes. }
function InactivityMinutes(Value: LongInt): String;
begin
  InactivityMinutes := aonoff(Value = 0, 'Disabled',
    cstrl(Value) + ' minutes');
end;

{ Describe the selected door drop file. }
function DropFileDescription(Format: Byte): String;
begin
  case Format of
    1: DropFileDescription := 'GAP (DOOR.SYS)';
    2: DropFileDescription := 'RBBS-PC (DORINFO1.DEF)';
    3: DropFileDescription := 'WWIV (CHAIN.TXT)';
    4: DropFileDescription := 'PCBoard (PCBOARD.SYS)';
  else
    DropFileDescription := 'None';
  end;
end;

{ Update Config.MultiNode and Config.NodeTask during pogenvar. }
procedure pogenvar;
var
  TimeoutKey, Key: Char;  { Timeout key and key for pogenvar }
begin
  repeat
    sysophead('BBS Site Information');
    printopt('A. System name         ', qstr(Config.BBSName));
    printopt('B. System phone #      ', qstr(Config.BBSPhone));
    printopt('C. System location     ', qstr(Config.BBSLocation));
    printopt('D. SysOp name          ', qstr(Config.SysOpName));
    printopt('E. System password     ', qstr(Config.SysOpPW));
    printopt('!. Password Encryption ', '`0E' + yesno(Config.HiddenPW));
    nl;
    printopt2(39, 'F. Multinode system    ', syn(Config.MultiNode),
      'M. Area compression    ', yesno(Config.CompressBases));
    printopt2(39, 'G. Use TASK= as node   ', syn(Config.NodeTask),
      'N. SysOp log type      ', SysOpLogModes[Config.SLogType]);
    printopt2(39, 'H. Node checking       ', cstrl(Config.NodeCheck) + ' seconds',
      'O. SysOp log colour    ', syn(not Config.StripCLog));
    printopt2(39, 'I. Inactivity bell     ', InactivityMinutes(Config.TimeoutBell),
      'P. # SysOp backlogs    ', cstrl(Config.BackSysOpLogs) + ' days');
    printopt2(39, 'J. Inactivity logoff   ', InactivityMinutes(Config.Timeout),
      'R. Global trapping     ', yesno(Config.GlobalTrap));
    printopt2(39, 'K. Local inactivity?   ', yesno(Config.LocalTimeout),
      'S. Highbit user info   ', syn(Config.HighBitInfo));
    printopt2(39, 'L. Bulletin prefix     ', qstr(Config.BulletPrefix),
      'T. User info colour    ', syn(not Config.KillColor));
    nl;
    printopt('U. SysOp ACS           ', qstr(Config.SOP));
    printopt('V. Co-SysOp ACS        ', qstr(Config.CSOP));
    printopt('W. SysOp LoginPW ACS   ', qstr(Config.SPW));
    getselection(Key, 'QABCDEFGHIJKLMNOPRSTUVW!');
    case Key of
      '!':
        begin
          sprint('`07When password encryption is enabled, the password text will not be stored');
          sprint('in the user records.  All password checks will be done on the password CRC');
          sprint('value (an effective one-way encryption).  Passwords can only be changed in');
          sprint('this mode.');
          nl;
          sprint('When password encryption is disabled, the password text will be stored in');
          sprint('the user records in addition to the password CRC.  All password checks will');
          sprint('still be done using the password CRC.  Passwords can be viewed (by the ');
          sprint('SysOp) and changed in this mode.');
          pausemsg('`0EPlease use the USERS utility to toggle this feature.');
        end;
      'A': input('`07Enter system name:~SM`09:`1F', Config.BBSName, 78, 0, 0);
      'B': inputphone('`07Enter system phone number: `1F', Config.BBSPhone, 2);
      'C': input('`07Enter system location: `1F', Config.BBSLocation, 50, 0, 0);
      'D': input('`09Enter SysOp name: `1F', Config.SysOpName, 30, 0, 0);
      'E': input('`09Enter SysOp password: `1F', Config.SysOpPW, 20, 1, 0);
      'F': Config.MultiNode := not Config.MultiNode;
      'G': Config.NodeTask := pynq(
        '`0CUse TASK= environment if node is not passed with -Nnn parameter? [~&Y]: `0B', True);
      'H': ini('`09Enter node checking threshold (0-255 seconds): `1F', Config.NodeCheck, 0, 255);
      'I', 'J':
        begin
          case Key of
            'I': lprompt('`09(E)nable or (D)isable inactivity warning? `0B');
            'J': lprompt('`09(E)nable or (D)isable inactivity logoff? `0B');
          end;
          onek(TimeoutKey, ^M'ED');
          if TimeoutKey = 'D' then
            case Key of
              'I': Config.TimeoutBell := 0;
              'J': Config.Timeout := 0;
            end
          else if TimeoutKey = 'E' then
          begin
            nl;
            case Key of
              'I': ini('`09Enter inactivity warning minutes (~&1-~&2): `1F', Config.TimeoutBell, 1, 30);
              'J': ini('`09Enter inactivity timeout minutes (~&1-~&2): `1F', Config.Timeout, 1, 30);
            end;
            if Config.Timeout <= Config.TimeoutBell then Config.Timeout := 0;
          end;
        end;
      'K': Config.LocalTimeout := not Config.LocalTimeout;
      'L': inputset('`09Enter bulletin file prefix: `1F', Config.BulletPrefix, 7, DosNameChars);
      'M':
        begin
          sprint('`07Area compression causes unaccessable areas to be "hidden", and successive');
          sprint('areas "compressed" to use consecutive area numbers.  The dynamic nature of');
          sprint('this feature causes a _severe_ speed tradeoff (slowing down overall system');
          sprint('performance).  While not all systems will experience the speed decrease, it is');
          sprint('*still* _highly_ recommended that area compression be left *disabled*.');
          nl;
          Config.CompressBases := pynq('`0CEnable area compression? [~&Y]: `0B', False);
          if Config.CompressBases then
          begin
            sprompt('`0EAdjusting message/file area tables . . . ');
            COMMON.newcomptables;
          end;
        end;
      'N': Config.SLogType := (Config.SLogType + 1) mod 3;
      'O': Config.StripCLog := not Config.StripCLog;
      'P': ini('`09Enter # days to retain SysOp logs (~&1-~&2): `1F', Config.BackSysOpLogs, 1, 99);
      'R': Config.GlobalTrap := not Config.GlobalTrap;
      'S': Config.HighBitInfo := pynq('`0CAllow highbit in user information fields? [~&Y]: `0B', True);
      'T': Config.KillColor := not pynq('`0CAllow colour in user information fields? [~&Y]: `0B', True);
      'U': inputdefault('`07Enter SysOp ACS:~SM`09:`1F', Config.SOP);
      'V': inputdefault('`07Enter Co-SysOp ACS:~SM`09:`1F', Config.CSOP);
      'W': inputdefault('`07Enter SysOp Login PW ACS:~SM`09:`1F', Config.SPW);
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update Config.ChatReason and Config.ChatTime during pochat. }
procedure pochat;
var
  Key: Char;  { Key for pochat }
begin
  repeat
    sysophead('SysOp Chat/Paging Configuration');
    printopt('A. Paging length       ', cstrl(Config.ChatPageLen));
    printopt('B. Paging attempts     ', cstrl(Config.ChatAttempts));
    printopt('C. SysOp chat colour   ',
      colorcode(Config.SysopColor) + colorname(Config.SysopColor));
    printopt('D. User chat colour    ',
      colorcode(Config.UserColor) + colorname(Config.UserColor));
    printopt('E. Ask for reason?     ', syn(Config.ChatReason));
    printopt('F. Refund chat time?   ', syn(Config.ChatTime));
    printopt('G. External chat       ', aonoff(Config.ExternalChat = '',
      '*Inactive*', qstr(Config.ExternalChat)));
    printopt('H. External doortype   ', DropFileDescription(Config.ChatDoorType));
    printopt('I. Auto chat capture   ', ChatCaptureModes[Ord(Config.AutoChatOpen)]);
    getselection(Key, 'QABCDEFGHI');
    case Key of
      'A': ini('`09Enter paging length (~&1-~&2 seconds): `1F', Config.ChatPageLen, 5, 255);
      'B': ini('`09Enter maximum # of chat attempts (~&1-~&2): `1F', Config.ChatAttempts, 0, 99);
      'C': inputcolor('`07Enter SysOp chat colour:', Config.SysopColor);
      'D': inputcolor('`07Enter User chat colour:', Config.UserColor);
      'E': Config.ChatReason := not Config.ChatReason;
      'F': Config.ChatTime := not Config.ChatTime;
      'G': input('`07Enter external chat door command:~SM`09:`1F', Config.ExternalChat, 70, 0, 0);
      'H': Config.ChatDoorType := (Config.ChatDoorType + 1) mod 5;
      'I': Config.AutoChatOpen := not Config.AutoChatOpen;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update Config.Heartbeat and Config.WFCBlankTime during powfc. }
procedure powfc;
var
  Key, BlankingKey: Char;  { Key and blanking key for powfc }
begin
  repeat
    sysophead('Waiting-For-Caller Configuration');
    printopt2(39, 'A. Header Border   ', cstrl(Config.WFC[1]),
      'E. Window Title   ', cstrl(Config.WFC[5]));
    printopt2(39, 'B.   *Text         ', cstrl(Config.WFC[2]),
      'F.   *Border      ', cstrl(Config.WFC[4]));
    printopt2(39, 'C.   *HighText     ', cstrl(Config.WFC[3]),
      'G.   *Text        ', cstrl(Config.WFC[6]));
    printopt2(39, '', '', 'H.   *Field       ', cstrl(Config.WFC[7]));
    printopt2(39, 'D. Status line     ', cstrl(Config.WFC[10]),
      'I.   *Message     ', cstrl(Config.WFC[8]));
    printopt2(39, '', '', 'J.   *Graph       ', cstrl(Config.WFC[9]));
    nl;
    lprint(colorcode(Config.WFC[1]) + 'Ú~EFÄ77¿`07');
    lprint(colorcode(Config.WFC[1]) + '³ ' +
      colorcode(Config.WFC[2]) + 'Header regular text~EE33' +
      colorcode(Config.WFC[3]) + 'Header highlighted text ' +
      colorcode(Config.WFC[1]) + '³`07');
    lprint(colorcode(Config.WFC[1]) + 'À~EFÄ77Ù`07');
    lprint(colorcode(Config.WFC[4]) + 'Ú~EFÄ18¿ÚÄÄÄ¿Ú' +
      colorcode(Config.WFC[5]) + ' Window title ' +
      colorcode(Config.WFC[4]) + '~EFÄ16¿Ú~EFÄ20¿`07');
    lprint(colorcode(Config.WFC[4]) + '³' +
      colorcode(Config.WFC[8]) + ' Window messages  ' +
      colorcode(Config.WFC[4]) + '³³ ' +
      colorcode(Config.WFC[9]) + '±' +
      colorcode(Config.WFC[4]) + ' ³³' +
      colorcode(Config.WFC[6]) + '~EE30' +
      colorcode(Config.WFC[4]) + '³³' +
      colorcode(Config.WFC[6]) + ' Text     ' +
      colorcode(Config.WFC[7]) + 'Field     ' +
      colorcode(Config.WFC[4]) + '³`07');
    lprint(colorcode(Config.WFC[4]) + 'À~EFÄ18ÙÀÄÄÄÙÀ~EFÄ30ÙÀ~EFÄ20Ù`07');
    lprint(colorcode(Config.WFC[10]) + ' Status: Status line~EE36' +
      etime(ltime) + '`07');
    nl;
    printopt2(39, 'K. Audio Heartbeat ', syn(Config.Heartbeat),
      'L. Screen blank   ', InactivityMinutes(Config.WFCBlankTime));
    getselection(Key, 'QABCDEFGHIJKL'^M);
    if (Key >= 'A') and (Key <= 'J') then
      inputcolor('`07Enter WFC colour attribute:', Config.WFC[Pos(Key, WFCColorKeys)])
    else if Key = 'K' then Config.Heartbeat := not Config.Heartbeat
    else if Key = 'L' then
    begin
      lprompt('`09(E)nable or (D)isable WFC screen blanking? `0B');
      onek(BlankingKey, ^M'ED');
      if BlankingKey = 'D' then Config.WFCBlankTime := 0;
      if BlankingKey = 'E' then
        ini('~SM`09Enter WFC screen blanking interval minutes (~&1-~&2): `1F',
          Config.WFCBlankTime, 1, 255);
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update DoorBatchName and Config.EnvSpace during poutil. }
procedure poutil;
var
  Key, EnvironmentKey: Char;  { Key and environment key for poutil }
begin
  repeat
    sysophead('External Utility Configuration');
    printopt('A. Batch file ext.      ', Config.BatchFileExt);
    printopt('B. OS environment set   ', aonoff(Config.EnvSpace > 0,
      cstrl(Config.EnvSpace), yesno(False)));
    printopt('C. Full screen editor   ', qstr(Config.FSECmd));
    printopt('D. FSE drop file type   ', DropFileDescription(Config.FSEDoorType));
    printopt('E. Memory swapping      ', yesno(Config.SwapShell));
    printopt('F. Swapping type        ', SwapModeLabels[Config.SwapShellType]);
    printopt('G. Swap for DOS shell   ', yesno(Config.SwapOnDOSShell));
    printopt('H. Swap for archivers   ', yesno(Config.SwapOnArchive));
    printopt('I. Swap for protocols   ', yesno(Config.SwapOnXfer));
    printopt('J. Swap for doors       ', yesno(Config.SwapOnDoor));
    printopt('K. Swap for BAT files   ', yesno(Config.SwapOnSysBat));
    printopt('L. Swap for FSE         ', yesno(Config.SwapOnFSE));
    printopt('M. Swap for DOS event   ', yesno(Config.SwapOnEvent));
    printopt('N. Swap shell storage   ', qstr(Config.SwapPath));
    getselection(Key, 'QABCDEFGHIJKLMN');
    case Key of
      'A':
        begin
          inputset('`09Enter batch file extension: `1F', Config.BatchFileExt, 3, DosNameChars);
          DoorBatchName := ConfigDir + '\TGTEMP.' + Config.BatchFileExt;
        end;
      'B':
        begin
          lprompt('`09(E)nable or (D)isable environment space setting? `0B');
          onek(EnvironmentKey, ^M'ED');
          if EnvironmentKey = 'D' then Config.EnvSpace := 0
          else if EnvironmentKey = 'E' then
          begin
            nl;
            inw('`09Operating System environment space (~&1-~&2): `1F',
              Integer(Config.EnvSpace), 127, 1024);
          end;
        end;
      'C': input('`09Enter FSE command: `1F', Config.FSECmd, 40, 0, 0);
      'D': Config.FSEDoorType := (Config.FSEDoorType + 1) mod 5;
      'E': Config.SwapShell := not Config.SwapShell;
      'F': Config.SwapShellType := (Config.SwapShellType + 1) mod 3;
      'G': Config.SwapOnDOSShell := not Config.SwapOnDOSShell;
      'H': Config.SwapOnArchive := not Config.SwapOnArchive;
      'I': Config.SwapOnXfer := not Config.SwapOnXfer;
      'J': Config.SwapOnDoor := not Config.SwapOnDoor;
      'K': Config.SwapOnSysBat := not Config.SwapOnSysBat;
      'L': Config.SwapOnFSE := not Config.SwapOnFSE;
      'M': Config.SwapOnEvent := not Config.SwapOnEvent;
      'N': inputpath('`07Enter swap shell path:~SM`09:`1F', Config.SwapPath, 75, True);
    end;
  until (Key = 'Q') or HangUp;
end;

{ Edit file access using sysophead. }
procedure EditFileAccess;
var
  Key: Char;  { Key for EditFileAccess }
begin
  repeat
    sysophead('File System Configuration - Access Setup');
    printopt('A. List unvalidated ACS     ', qstr(Config.SeeUnval));
    printopt('B. DL unvalidated ACS       ', qstr(Config.DLUnval));
    printopt('C. DL ''failed'' file ACS     ', qstr(Config.DLUnavail));
    printopt('D. Auto val/credit ul ACS   ', qstr(Config.ULValReq));
    printopt('E. File password ACS        ', qstr(Config.FilePWACS));
    printopt('F. Blind upload ACS         ', qstr(Config.BlindULACS));
    getselection(Key, 'QABCDEF');
    case Key of
      'A': inputdefault('`07Enter view unvalidated files ACS:~SM`09:`1F', Config.SeeUnval);
      'B': inputdefault('`07Enter download unvalidated files ACS:~SM`09:`1F', Config.DLUnval);
      'C': inputdefault('`07Enter download ''failed'' files ACS:~SM`09:`1F', Config.DLUnavail);
      'D': inputdefault('`07Enter ACS for automated file validation and user credit:~SM`09:`1F', Config.ULValReq);
      'E': inputdefault('`07Enter add password to uploads ACS:~SM`09:`1F', Config.FilePWACS);
      'F': inputdefault('`07Enter blind upload ACS:~SM`09:`1F', Config.BlindULACS);
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update Config.ULBase and Config.SearchDup during pofilesconfig. }
procedure pofilesconfig;
var
  Key: Char;  { Key for pofilesconfig }
  I: Integer;

  { Evaluate DriveUpdateFrequency using Hours and cstrl. }
  function DriveUpdateFrequency(Hours: Byte): String;
  begin
    case Hours of
      0: DriveUpdateFrequency := 'Every call';
      255: DriveUpdateFrequency := 'Never';
    else
      DriveUpdateFrequency := cstrl(Hours) + ' hours';
    end;
  end;

  { Select upload area and update Name. }
  procedure SelectUploadArea(Caption: AreaEditorText; var Area: AreaEditorText);
  var
    Name: String[8];  { Name for SelectUploadArea }
    Number, PreviousArea: Integer;  { Number and previous area for SelectUploadArea }
  begin
    Name := Area;
    inputset('`09Enter ' + Caption + ' area name: `1F', Name, 8, DosNameChars);
    Number := FindAreaIdx(Name, False, False);
    if Number >= 0 then
    begin
      PreviousArea := CurrentFileAreaNum;
      loadfileboard(Number);
      nl;
      sprint('`07Selected area: `0E' + CurrentFileArea.Desc);
      if pynq('`0CUse this? [~&Y]: `0B', True) then Area := Name;
      loadfileboard(PreviousArea);
    end
    else pausemsg('File area does not exist.');
  end;

begin
  repeat
    sysophead('File System Configuration');
    printopt('A. User access configuration', '');
    nl;
    printopt2(41, 'B. Sysop area         ', Config.SysOpULBase,
      'L. File:User points   ', cstrl(Config.ULFPForFile) + ':' +
        cstrl(Config.ULFPForUser) + ' points');
    printopt2(41, 'C. Default UL area    ', Config.ULBase,
      'M. List uploader      ', syn(Config.ShowULName));
    printopt2(41, 'D. Search dupes       ', onoff(Config.SearchDup),
      'N. Download type      ', DownloadCheckLabels[Config.DLCheckType]);
    printopt2(41, 'E. Match extension    ', onoff(Config.NoDupeExt),
      'O. Global download    ', onoff(Config.GlobalDL));
    printopt2(41, 'F. Import FILE_ID     ', syn(Config.ImportFileID),
      'P. DL descriptions    ', syn(Config.AllowDLDesc));
    printopt2(41, 'G. Reformat FILE_ID   ', syn(not Config.TruncDesc),
      'R. FP for unlisted    ', cstrl(Config.UnlistFP) + ' points');
    printopt2(41, 'H. UL time refund     ', cstrl(Config.ULRefund) + '%',
      'S. Gifspec type       ', GIFSpecLabels[Config.GIFSpecType]);
    printopt2(41, 'I. Min ul space       ', cstrl(Config.MinSpaceUL) + 'K',
      'T. Pause before dir   ', yesno(Config.PauseBefore));
    printopt2(41, 'J. Text viewing       ', yesno(Config.textview),
      'U. CD-ROM table-upd   ', DriveUpdateFrequency(Config.Drive_TblUpd));
    printopt2(41, 'K. Kilobytes:point    ', cstrl(Config.ULFPKByte) + 'K',
      'V. Upload testing     ', UploadTestLabels[Config.FileTest]);
    nl;
    printopt('W. Upload processor   ', qstr(Config.VirusScanner) +
      ', errorlevel `0E' + cstrl(Config.PassedErrLvl));
    printopt('X. Use TESTINFO.DAT   ', syn(Config.UseTESTINFO) +
      aonoff(Config.UseTESTINFO, ', ' + qstr(Config.TestPath), ''));
    getselection(Key, 'QABCDEFGHIJKLMNOPRSTUVWX');
    case Key of
      'A': EditFileAccess;
      'B': SelectUploadArea('sysop upload', Config.SysOpULBase);
      'C':
        if pynq('`0CDefine default upload area for unlisted uploads? [~&Y]: `0B', True) then
          SelectUploadArea('default uploads (unlisted)', Config.ULBase)
        else Config.ULBase := '';
      'D': Config.SearchDup := not Config.SearchDup;
      'E': Config.NoDupeExt := not Config.NoDupeExt;
      'F': Config.ImportFileID := not Config.ImportFileID;
      'G': Config.TruncDesc := not Config.TruncDesc;
      'H': ini('`09Enter UL time refund percentage (0-255): `1F', Config.ULRefund, 0, 255);
      'I': inw('`09Enter minimum kilobytes for uploads (1-65535): `1F',
        Integer(Config.MinSpaceUL), 0, -1);
      'J': Config.textview := not Config.textview;
      'K': inw('`09Enter UL base K-bytes (0-32767): `1F', Integer(Config.ULFPKByte), 0, 32767);
      'L':
        begin
          inw('`09Enter UL points for file (0-255): `1F', Integer(Config.ULFPForFile), 0, 255);
          inw('`09Enter UL points for user (0-255): `1F', Integer(Config.ULFPForUser), 0, 255);
        end;
      'M': Config.ShowULName := not Config.ShowULName;
      'N':
        begin
          for I := 0 to 2 do
            sprint('  ' + cstrl(I) + '. ' + DownloadCheckLabels[I]);
          nl;
          ini('`09Select download checking system (~&1-~&2): `1F', Config.DLCheckType, 0, 2);
        end;
      'O': Config.GlobalDL := not Config.GlobalDL;
      'P': Config.AllowDLDesc := not Config.AllowDLDesc;
      'R': ini('`09Enter file points for unlisted downloads (~&1-~&2): `1F', Config.UnlistFP, 0, 255);
      'S': Config.GIFSpecType := (Config.GIFSpecType + 1) mod 2;
      'T': Config.PauseBefore := not Config.PauseBefore;
      'U':
        begin
          sprint('`07Telegard stores the label for each CD in your CD-ROM drive.  These labels');
          sprint('determine which CD is loaded, and subsequently the files that are available');
          sprint('for download.  This table update value should be adjusted depending on how');
          sprint('your system is setup.  The more frequently you update the tables the more');
          sprint('accurate your CD-ROM table will be, but this comes at a performance loss for');
          sprint('each CD-ROM drive you have.  The suggested values are:');
          nl;
          sprint('`0E                   One or two CD-ROM drives   Every Call');
          sprint('     CD-ROM carosel/Networked CD-ROM drives   6 hours`07');
          nl;
          sprint('Depending on how often you update your CDs in the CD-ROM drives, adjust');
          sprint('this update time accordingly.');
          nl;
          ini('`09Enter update time in hours (0=Every Call, 255=Never) (~&1-~&2): `0B',
            Config.Drive_TblUpd, 0, 255);
        end;
      'V': Config.FileTest := (Config.FileTest + 1) mod 3;
      'W':
        begin
          input('`07Enter upload processor command line (full path):~SM`09:`1F',
            Config.VirusScanner, 75, 0, 0);
          ini('~SM`09Enter successful test errorlevel (~&1-~&2): `1F', Config.PassedErrLvl, 0, 255);
        end;
      'X':
        begin
          Config.UseTESTINFO := pynq('`0CUse TESTINFO.DAT (if created by upload processor)? [~&Y]: `0B', True);
          if Config.UseTESTINFO then
            inputpath('`09Enter TESTINFO.DAT path: `1F', Config.TestPath, 40, True);
        end;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update Config.MonoScreen and Config.ScreenSize during pohardware. }
procedure pohardware;
var
  Reserved: Byte;  { Reserved storage }
  Key, FailureKey: Char;  { Key and failure key for pohardware }
begin
  repeat
    sysophead('Hardware Configuration');
    printopt('A. Audio hours            ', timerange(Config.AudioLowTime, Config.AudioHiTime));
    printopt('B. Monochrome display     ', syn(Config.MonoScreen));
    printopt('C. Screen size            ', ScreenSizeLabels[Config.ScreenSize]);
    printopt('D. Use BIOS for video     ', yesno(Config.UseBIOS));
    printopt('E. CGA snow suppression   ', yesno(Config.CGASnow));
    printopt('F. Use EMS for overlay    ', yesno(Config.UseEMS));
    printopt('G. Printer port           ', 'LPT' + cstrl(Config.PrinterPort));
    printopt('H. Openfile time delay    ', cstrl(Config.OpenFileDelay));
    printopt('I. Openfile threshold     ', aonoff(Config.OpenFileAtt = 0,
      cstrl(Config.OpenFileAbort) + ' seconds',
      cstrl(Config.OpenFileAtt) + ' attempts'));
    printopt('J. Openfile timeout       ', cstrl(Config.OpenFileTimeout));
    printopt('R. Openfile defaults', '');
    getselection(Key, 'QABCDEFGHIJR');
    case Key of
      'A': inputtimerange('`0CDo you want to declare console audio hours? [~&Y]: `0B',
        Config.AudioLowTime, Config.AudioHiTime);
      'B':
        begin
          Config.MonoScreen := not Config.MonoScreen;
          if Config.MonoScreen then TextAttr := 7;
        end;
      'C': Config.ScreenSize := (Config.ScreenSize + 1) mod 4;
      'D':
        begin
          Config.UseBIOS := not Config.UseBIOS;
          DirectVideo := not Config.UseBIOS;
        end;
      'F': Config.UseEMS := not Config.UseEMS;
      'E':
        begin
          Config.CGASnow := not Config.CGASnow;
          CheckSnow := Config.CGASnow;
        end;
      'G': Config.PrinterPort := (Config.PrinterPort mod 3) + 1;
      'H': ini('`09Enter time delay between openfile attempts (~&1-~&2 seconds): `1F',
        Config.OpenFileDelay, 0, 255);
      'I':
        begin
          lprompt('`09Openfile threshold uses (A)ttempt Failure or (T)imed Failure? `0B');
          onek(FailureKey, ^M'AT');
          nl;
          if FailureKey = 'A' then
          begin
            ini('`09Enter number of openfile attempts before failure (~&1-~&2): `1F',
              Config.OpenFileAtt, 1, 255);
            Config.OpenFileAbort := 0;
          end
          else if FailureKey = 'T' then
          begin
            ini('`09Enter length of time before failure (~&1-~&2 seconds): `1F',
              Config.OpenFileAbort, 1, 255);
            Config.OpenFileAtt := 0;
          end;
        end;
      'J': ini('`09Enter length of time before "task delayed" message (~&1-~&2 seconds): `1F',
        Config.OpenFileTimeout, 0, 255);
      'R': if pynq('`0CReset openfile settings to default? [~&Y]: `0B', True) then
        begin
          Config.OpenFileTimeout := 30;
          Config.OpenFileAtt := 0;
          Config.OpenFileAbort := 90;
          Config.OpenFileDelay := 0;
        end;
    end;
  until (Key = 'Q') or HangUp;
  locknotify := Config.OpenFileTimeout;
  lockretries := Config.OpenFileAtt;
  locktimeout := Config.OpenFileAbort;
  lockdelay := Config.OpenFileDelay;
end;

{ Update EditText and Config.ANSIType during pologin. }
procedure pologin;
var
  PasswordKey, Key: Char;  { Password key and key for pologin }
  AreaNumber, PreviousArea: LongInt;  { Area number and previous area for pologin }
  EditText: String[10];  { Edit text for pologin }
begin
  repeat
    sysophead('Login Procedure Configuration');
    case Config.ANSIType of
      1: EditText := 'Detect';
      2: EditText := 'Force No';
      3: EditText := 'Force Yes';
    else
      EditText := 'Ask';
    end;
    printopt2(41, 'A. Ansi Login           ', EditText,
      'N. Hack warning area    ', aonoff(Config.WatchArea = '', 'Disabled', Config.WatchArea));
    printopt2(41, 'B. Login attempts       ', cstrl(Config.MaxLogonTries) + ' attempts',
      'O. PW inquiry area      ', aonoff(Config.InquiryArea = '', 'Disabled', Config.InquiryArea));
    printopt2(41, 'C. Login timelimit      ', cstrl(Config.MaxLogonMins) + ' mins',
      'P. Last callers kept    ', cstrl(Config.LastCallers) + ' days');
    printopt2(41, 'D. Check data #         ', syn(Config.DataPW),
      'R. Password updates     ', aonoff(Config.PassDays = 0, 'Disabled',
        cstrl(Config.PassDays) + ' days'));
    printopt2(41, 'E. Check voice #        ', syn(Config.VoicePW),
      'S. Alias/Handles        ', yesno(Config.AllowAlias));
    printopt2(41, 'F. Local security       ', yesno(Config.LocalSec),
      'T. Login last callers   ', aonoff(Config.LCallInLogon = 0, 'Disabled',
        aonoff(Config.LCallInLogon = 1, 'Handles', 'Realnames')));
    printopt2(41, 'G. Display security     ', yesno(Config.DisplaySec),
      'U. Login menu           ', Config.LogonMenu);
    printopt2(41, 'H. Offhook for local    ', syn(Config.OffHookLocalLogon),
      'V. Local statistics     ', yesno(Config.UpdateLocal));
    printopt2(41, 'I. Force voting         ', syn(Config.ForceVoting),
      'W. No timeleft bank?    ', yesno(Config.TimeLeftBank));
    printopt2(41, 'J. Check multi-logins   ', syn(Config.CheckMulti),
      'X. Language prompt      ', yesno(Config.LanguageFirst));
    printopt('K. IEMSI logins         ', syn(Config.IEMSI));
    printopt('L. Minimum bps rate     ', cstrl(Config.MinBaud) + ' bps');
    printopt('M. ANSI/RIP bps rate    ', cstrl(Config.GraphicsBaud) + ' bps');
    getselection(Key, 'QABCDEFGHIJKLMNOPRSTUVWX');
    case Key of
      'A': Config.ANSIType := (Config.ANSIType + 1) mod 4;
      'B': ini('`09Enter maximum login attempts (~&1-~&2): `1F', Config.MaxLogonTries, 1, 255);
      'C': ini('`09Enter minutes to complete login (~&1-~&2): `1F', Config.MaxLogonMins, 1, 255);
      'D': Config.DataPW := not Config.DataPW;
      'E': Config.VoicePW := not Config.VoicePW;
      'F': Config.LocalSec := not Config.LocalSec;
      'G': Config.DisplaySec := not Config.DisplaySec;
      'H': Config.OffHookLocalLogon := not Config.OffHookLocalLogon;
      'I': Config.ForceVoting := not Config.ForceVoting;
      'J': Config.CheckMulti := not Config.CheckMulti;
      'K': Config.IEMSI := not Config.IEMSI;
      'L': pickvalue('Minimum login speed?', Config.MinBaud);
      'M': pickvalue('Minimum graphics (Ansi/Avatar/RIP) speed?', Config.GraphicsBaud);
      'N', 'O':
        begin
          if Key = 'N' then EditText := Config.WatchArea
          else EditText := Config.InquiryArea;
          if Key = 'N' then
            inputset('`09Enter illegal login warning area: `1F', EditText, 8, DosNameChars)
          else
            inputset('`09Enter password inquiry area: `1F', EditText, 8, DosNameChars);
          nl;
          if EditText = '' then
          begin
            if Key = 'N' then Config.WatchArea := EditText
            else Config.InquiryArea := EditText;
          end
          else
          begin
            AreaNumber := FindAreaIdx(EditText, True, False);
            if AreaNumber >= 0 then
            begin
              PreviousArea := board;
              loadboard(AreaNumber);
              if (CurrentMsgArea.MBType = mLocal) and (CurrentMsgArea.MBPost = mPrivate) then
              begin
                sprint('`07Selected area: `0E' + CurrentMsgArea.Name);
                if pynq('`0CUse this? [~&Y]: `0B', True) then
                  if Key = 'N' then Config.WatchArea := EditText
                  else Config.InquiryArea := EditText;
              end
              else pausemsg('Message area must be local and private.');
              loadboard(PreviousArea);
            end
            else pausemsg('Message area does not exist.');
          end;
        end;
      'P': ini('`09Enter # of days to keep last caller entries (~&1-~&2): `1F', Config.LastCallers, 1, 255);
      'R':
        begin
          lprompt('`09(E)nable or (D)isable forced password updates? `0B');
          onek(PasswordKey, ^M'ED');
          if PasswordKey = 'D' then Config.PassDays := 0;
          if PasswordKey = 'E' then
          begin
            nl;
            inw('`09Enter forced password update interval (1-365): `1F', Integer(Config.PassDays), 1, 365);
          end;
        end;
      'S': Config.AllowAlias := not Config.AllowAlias;
      'T':
        begin
          Config.LCallInLogon := (Config.LCallInLogon + 1) mod 3;
          if (not Config.AllowAlias) and (Config.LCallInLogon = 1) then Inc(Config.LCallInLogon);
        end;
      'U': inputset('`09Enter login/starting menu: `1F', Config.LogonMenu, 8, DosNameChars);
      'V': Config.UpdateLocal := not Config.UpdateLocal;
      'W': Config.TimeLeftBank := pynq(
        '`0CSwitch to timebank (if available) if user runs out of time? [~&Y]: `0B', True);
      'X': Config.LanguageFirst := not Config.LanguageFirst;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Return Description. }
function ModemFlowDescription: String;
var
  Description: String;  { Description for ModemFlowDescription }
begin
  if (xonxoff in Modem.Flags) and (ctsrts in Modem.Flags) then Description := 'Xnn/nTS (h/sw)'
  else if xonxoff in Modem.Flags then Description := 'XON/XOFF (sw)'
  else if ctsrts in Modem.Flags then Description := 'CTS/RTS (hw)'
  else Description := 'Disabled';
  ModemFlowDescription := Description;
end;

{ Describe the selected modem command. }
function ModemCommandDescription(Command: AreaEditorText): AreaEditorText;
var
  Display: AreaEditorText;  { Display for ModemCommandDescription }
  I: Integer;
begin
  Display := '';
  for I := 1 to Length(Command) do
    case Command[I] of
      #0..#27: Display := Display + '`09^' + Chr(Ord(Command[I]) + 64) + '`0B';
      '~': Display := Display + '`09~`0B';
    else
      Display := Display + Command[I];
    end;
  ModemCommandDescription := qstr(Display);
end;

{ Update Seconds and Fraction during ModemDelayDescription. }
function ModemDelayDescription(Tenths: Byte): String;
var
  Seconds, Fraction: Byte;  { Seconds and fraction for ModemDelayDescription }
begin
  Seconds := Tenths div 10;
  Fraction := Tenths mod 10;
  ModemDelayDescription := cstrl(Seconds) + LangChar(98, 1) +
    cstrl(Fraction) + ' secs';
end;

{ Edit modem command and update EntryText. }
procedure EditModemCommand(var Command: String; Caption: String; MaxLength: Integer);
var
  I: Integer;
  EntryText: String;  { Entry text for EditModemCommand }
begin
  EntryText := Command;
  I := 1;
  while I <= Length(EntryText) do
  begin
    case EntryText[I] of
      #13: EntryText[I] := '|';
      #0..#12, #14..#27:
        begin
          EntryText[I] := Chr(Ord(EntryText[I]) + 64);
          Insert('^', EntryText, I);
        end;
    end;
    Inc(I);
  end;
  sprint('`0EUse: "^" preceding control codes (^@..^[)');
  sprint('     "|" for a carriage return');
  sprint('     "~" for a half-second delay');
  input('~SM`07Enter modem ' + Caption + ' string:~SM`09:`1F', EntryText, MaxLength, 1, 0);
  for I := 1 to Length(EntryText) do
    case EntryText[I] of
      '|': EntryText[I] := #13;
      '^': if (I <> Length(EntryText)) and (EntryText[I + 1] in ['@'..'[']) then
        begin
          EntryText[I] := Chr(Ord(EntryText[I + 1]) - 64);
          Delete(EntryText, I + 1, 1);
        end;
    end;
  Command := EntryText;
end;

{ Edit modem result codes and update Reserved. }
procedure EditModemResultCodes;
var
  Code, Row, RowCount, Speed: Integer;  { Code, row, row count and speed for EditModemResultCodes }
  Key: Char;  { Key for EditModemResultCodes }
  Reserved: Boolean;  { Reserved storage }
  Rows: array[1..13] of AreaEditorText;  { Rows table for EditModemResultCodes }
begin
  Reserved := False;
  repeat
    sysophead('Modem Configuration - Result Codes');
    printopt('1. Successful       ', qstr(Modem.Code_OK));
    printopt('2. Command error    ', qstr(Modem.Code_Error));
    printopt('3. No carrier       ', qstr(Modem.Code_NoCarrier));
    printopt('4. Phone ringing    ', qstr(Modem.Code_Ring));
    printopt('5. ARQ connection   ', qstr(Modem.Code_ARQ));
    nl;
    for Row := 1 to 13 do Rows[Row] := '';
    Code := 0;
    for Row := 1 to 25 do
      if SysopValues[Row] > 0 then Inc(Code);
    RowCount := Code div 2;
    if Code mod 2 <> 0 then Inc(RowCount);
    Code := Ord('A');
    Row := 1;
    for Speed := 1 to 25 do
    begin
      if SysopValues[Speed] > 0 then
      begin
        Rows[Row] := '`07' + Rows[Row] + mln(Chr(Code) + '. Connect ' +
          mln(cstrl(SysopValues[Speed]), 6) + '   ' +
          qstr(Modem.Code_Connect[Speed]), 39);
        Inc(Code);
        if Code = Ord('Q') then Inc(Code);
      end;
      if Row = RowCount then Row := 1 else Inc(Row);
    end;
    for Row := 1 to RowCount do sprint(Rows[Row]);
    getselection(Key, 'Q12345ABCDEFGHJIKLMNOPRSTUVWXYZ');
    case Key of
      '1': input('`09Enter successful: `1F', Modem.Code_OK, 16, 1, 0);
      '2': input('`09Enter command error: `1F', Modem.Code_Error, 16, 1, 0);
      '3': input('`09Enter no carrier: `1F', Modem.Code_NoCarrier, 16, 1, 0);
      '4': input('`09Enter phone ringing: `1F', Modem.Code_Ring, 16, 1, 0);
      '5': input('`09Enter ARQ connect string: `1F', Modem.Code_ARQ, 16, 1, 0);
      'A'..'P':
        begin
          Row := Ord(Key) - 64;
          if SysopValues[Row] > 0 then
            input('`09Enter connect ' + cstrl(SysopValues[Row]) + ' bps string: `1F',
              Modem.Code_Connect[Row], 16, 1, 0);
        end;
      'R'..'Z':
        begin
          Row := Ord(Key) - 65;
          if SysopValues[Row] > 0 then
            input('`09Enter connect ' + cstrl(SysopValues[Row]) + ' bps string: `1F',
              Modem.Code_Connect[Row], 16, 1, 0);
        end;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Export modem definition and update FileName. }
procedure ExportModemDefinition;
var
  FileName: String[10];  { File name for ExportModemDefinition }
  Flags: String;  { Flags for ExportModemDefinition }
  F: Text;  { File opened using Config.DataPath }
  I: Integer;
begin
  nl;
  FileName := 'EXPORT';
  inputset('`09Enter .MDF filename for export: `1F', FileName, 8, DosNameChars);
  if FileName <> '' then
  begin
    Assign(F, Config.DataPath + FileName + '.MDF');
    OpenFile(F, -1, 0);
    if IOResult > 0 then Rewrite(F)
    else Append(F);
    nl;
    sprompt('`07Exporting to ' + FileName + '.MDF file . . . `0B');
    WriteLn(F, 'MODEM      ' + Modem.Desc);
    WriteLn(F, 'SPEED      ' + cstrl(Modem.WaitBaud));
    WriteLn(F, 'LOCKED     ' + cstrl(Modem.LockedBaud));
    WriteLn(F, 'INIT       ' + Modem.Init);
    WriteLn(F, 'ANSWER     ' + Modem.Answer);
    WriteLn(F, 'HANGUP     ' + Modem.HangUp);
    WriteLn(F, 'OFFHOOK    ' + Modem.OffHook);
    WriteLn(F, 'OK         ' + Modem.Code_OK);
    WriteLn(F, 'ERROR      ' + Modem.Code_Error);
    WriteLn(F, 'RING       ' + Modem.Code_Ring);
    WriteLn(F, 'NOCARRIER  ' + Modem.Code_NoCarrier);
    WriteLn(F, 'DELAY_CMD  ' + cstrl(Modem.Delay_Cmd));
    WriteLn(F, 'DELAY_ASW  ' + cstrl(Modem.Delay_Answer));
    WriteLn(F, 'DELAY_DTR  ' + cstrl(Modem.Delay_DTR));
    for I := 1 to 25 do
      if SysopValues[I] > 0 then
        if SysopValues[I] <= 300 then
        begin
          if Modem.Code_Connect[I] <> 'CONNECT' then
            WriteLn(F, 'CONNECT ' + cstrl(SysopValues[I]) + ' ' + Modem.Code_Connect[I]);
        end
        else if Modem.Code_Connect[I] <> 'CONNECT ' + cstrl(SysopValues[I]) then
          WriteLn(F, 'CONNECT ' + cstrl(SysopValues[I]) + ' ' + Modem.Code_Connect[I]);
    WriteLn(F, 'CONNECTARQ ' + Modem.Code_ARQ);
    Flags := '';
    { The original appends these tokens to FileName and writes an empty FLAGS value. }
    if fossilhot in Modem.Flags then FileName := FileName + 'FOSHOT ';
    if dtrdrop in Modem.Flags then FileName := FileName + 'DTRDROP ';
    if xonxoff in Modem.Flags then FileName := FileName + 'XONXOFF ';
    if ctsrts in Modem.Flags then FileName := FileName + 'CTSRTS ';
    WriteLn(F, 'FLAGS      ' + Flags);
    WriteLn(F);
    Close(F);
    sprint(' Complete.');
    PauseScr;
  end;
end;

{ Import modem definition using *.MDF. }
procedure ImportModemDefinition;
var
  Selection, FileName: String[10];  { Selection and file name for ImportModemDefinition }
  Done: Boolean;  { Signals completion of the loop }
  Count: Integer;  { Count for ImportModemDefinition }
begin
  sysophead('Modem Definition Files (*.MDF) available:');
  dosdir(Config.DataPath, '*.MDF', False);
  nl;
  FileName := 'TELEGARD';
  inputset('`09Enter .MDF filename to import: `1F', FileName, 8, DosNameChars);
  if FileName <> '' then
    if exist(Config.DataPath + FileName + '.MDF') then
    begin
      Done := False;
      repeat
        listdefs(FileName + '.MDF', 'MODEM', Count);
        Selection := '';
        inputmain('`09Import modem definition # (1-' + cstrl(Count) +
          ',?:List,Q:Quit): `0B', Selection, ['0'..'9', '?', 'Q'], 0, 10, 1, 0);
        if (Selection <> '') and (Pos('?', Selection) = 0) then
          if Pos('Q', Selection) <> 0 then Done := True
          else readdef(FileName + '.MDF', 'MODEM', value(Selection), 3, Done);
      until Done;
    end
    else pausemsg('Definition file does not exist.');
end;

{ Edit modem definitions using lprompt. }
procedure EditModemDefinitions;
var
  Key: Char;  { Key for EditModemDefinitions }
begin
  sprint('`07Modem Definition Files (*.MDF) contain information about default modem');
  sprint('setups.  You can use one of these .MDF files to import pre-configured');
  sprint('setup for your modem.  You can also export to .MDF files so that others');
  sprint('can use your working modem configuration.');
  nl;
  lprompt('`09(E)xport Definition or (I)mport Definition: `0B');
  onek(Key, 'QEI'^M);
  if Key = 'E' then ExportModemDefinition
  else if Key = 'I' then ImportModemDefinition;
end;

{ Access MODEM.DAT. }
procedure pomodem(FromWFC: Boolean);
var
  FlowControl: Integer;  { Flow control for pomodem }
  Reserved: array[1..3] of Integer;  { Reserved storage }
  Key, SpeedKey: Char;  { Key and speed key for pomodem }
  Port: Byte;  { Port for pomodem }
  F: file of ModemRec;  { File opened using Config.DataPath }
begin
  { The node editor passes its one-based node number in the Boolean slot. }
  if not FromWFC then
    Assign(F, Config.DataPath + 'MODEM.DAT')
  else if not exist(Config.DataPath + 'MODEM' + cstrl(Byte(FromWFC)) + '.DAT') then
    Assign(F, Config.DataPath + 'MODEM.DAT')
  else
    Assign(F, Config.DataPath + 'MODEM' + cstrl(Byte(FromWFC)) + '.DAT');
  OpenFile(F, 64, SizeOf(ModemRec));
  Read(F, Modem);
  Close(F);
  repeat
    sysophead('Modem Configuration' + aonoff(not FromWFC,
      aonoff(Config.MultiNode, ' - Default (Use Node Manager for individual nodes)', ''),
      ' - Node ' + cstrl(Byte(FromWFC))));
    printopt('A. Modem description    ', Modem.Desc);
    printopt('B. Communication port   ', aonoff(Modem.ComPort = 0,
      'Local Only', 'COM' + cstrl(Modem.ComPort)));
    printopt('C. Port information     ', 'IRQ ' + cstrl(Modem.IRQ) +
      ', Base I/O address ' + Modem.Address);
    printopt('D. Maximum BPS rate     ', cstrl(Modem.WaitBaud) + ' bps');
    printopt('E. Locked BPS rate      ', aonoff(Modem.LockedBaud > 0,
      'Locked at ' + cstrl(Modem.LockedBaud) + ' bps', 'Disabled'));
    printopt('F. Init command         ', ModemCommandDescription(Modem.Init));
    printopt('G. Answer command       ', ModemCommandDescription(Modem.Answer));
    printopt('H. Hangup command       ', ModemCommandDescription(Modem.HangUp));
    printopt('I. Offhook command      ', ModemCommandDescription(Modem.OffHook));
    nl;
    printopt2(39, 'J. Flow control type    ', ModemFlowDescription,
      'O. Hangup w/DTR toggle   ', syn(dtrdrop in Modem.Flags));
    printopt2(39, 'K. Re-init timing       ', cstrl(Modem.ReinitTime) + ' mins',
      'P. Fossil in OS shell    ', aonoff(fossilhot in Modem.Flags, 'Active', 'Deactivated'));
    printopt2(39, 'L. Command delay        ', ModemDelayDescription(Modem.Delay_Cmd),
      'R. Answer after ring     ', cstrl(Modem.AnsRings));
    printopt2(39, 'M. Answer delay         ', ModemDelayDescription(Modem.Delay_Answer),
      'S. Ring counter reset    ', aonoff(Modem.AnsRings < 2, LangStr(7),
        cstrl(Modem.AnsReset) + ' secs'));
    printopt2(39, 'N. DTR drop delay       ', ModemDelayDescription(Modem.Delay_DTR), '', '');
    nl;
    printopt('T. Modem result codes', '');
    printopt('!. Modem Defintion Files', '');
    getselection(Key, 'QABCDEFGHIJKLMNOPRST!'^M);
    case Key of
      'B':
        if RemoteSession then pausemsg('`0CThis can only be changed locally!!')
        else
        begin
          Port := Modem.ComPort;
          ini('`09Enter COM port (0:Local,1-255): `1F', Port, 0, 255);
          if (Port >= 0) and (Port <= 255) then
          begin
            if pynq('`0CRemove old port? [~&Y]: `0B', True) then remove_port;
            Modem.ComPort := Port;
            Port := iport;
          end;
        end;
      'A': input('`09Modem description: `1F', Modem.Desc, 50, 0, 0);
      'D':
        if RemoteSession then pausemsg('`0CThis can only be changed locally!!')
        else
        begin
          sprint('`07This is the bps rate that will be used when waiting for calls');
          sprint('at the WFC menu.  This should be your modem''s MAXIMUM BPS RATE.');
          nl;
          sprint('The current speed is: `0B' + cstrl(Modem.WaitBaud) + ' bps');
          pickvalue('Modem speed?', Modem.WaitBaud);
        end;
      'E':
        begin
          sprint('`07This is the bps rate that will be used between the system and the modem when');
          sprint('the communications port is locked.  Note that for most high speed modems and');
          sprint('FOSSIL drivers, the best rate to use is 19200, 38400 or 57600 bps. VERY old');
          sprint('high speed modems and XT class machines can only support a rate of 9600 bps.');
          sprint('CONSULT YOUR MODEM MANUAL AND FOSSIL DRIVER DOCUMENTATION!');
          nl;
          sprint('Port now locked at: `0B' + aonoff(Modem.LockedBaud > 0,
            cstrl(Modem.LockedBaud) + ' bps', 'Disabled'));
          nl;
          sprompt(LockPortPrompt);
          onek(SpeedKey, 'QABCDEF'^M);
          case SpeedKey of
            'A'..'F':
              case SpeedKey of
                'A': Modem.LockedBaud := 0;
                'B': Modem.LockedBaud := 9600;
                'C': Modem.LockedBaud := 19200;
                'D': Modem.LockedBaud := 38400;
                'E': Modem.LockedBaud := 57600;
                'F': Modem.LockedBaud := 115200;
              end;
          end;
        end;
      'F': EditModemCommand(Modem.Init, 'init', 75);
      'G': EditModemCommand(Modem.Answer, 'answer', 40);
      'H': EditModemCommand(Modem.HangUp, 'hangup', 40);
      'I': EditModemCommand(Modem.OffHook, 'offhook', 40);
      'J':
        begin
          FlowControl := 0;
          if xonxoff in Modem.Flags then FlowControl := FlowControl + 1;
          if ctsrts in Modem.Flags then FlowControl := FlowControl + 2;
          case FlowControl of
            0, 2: Modem.Flags := Modem.Flags + [xonxoff];
            1: Modem.Flags := Modem.Flags - [xonxoff] + [ctsrts];
            3: Modem.Flags := Modem.Flags - [xonxoff, ctsrts];
          end;
        end;
      'K': ini('`09Enter length of inactivity before modem re-init (~&1-~&2 minutes): `1F',
        Modem.ReinitTime, 0, 255);
      'L': ini('`09Enter delay after sending command (~&1-~&2 1/10th second) `1F',
        Modem.Delay_Cmd, 0, 255);
      'M': ini('`09Enter delay before answering (~&1-~&2 1/10th second): `1F',
        Modem.Delay_Answer, 0, 255);
      'N': ini('`09Enter delay for dropping DTR (~&1-~&2 1/10th second): `1F',
        Modem.Delay_DTR, 0, 255);
      'O': if dtrdrop in Modem.Flags then Modem.Flags := Modem.Flags - [dtrdrop]
        else Modem.Flags := Modem.Flags + [dtrdrop];
      'P': if fossilhot in Modem.Flags then Modem.Flags := Modem.Flags - [fossilhot]
        else Modem.Flags := Modem.Flags + [fossilhot];
      'R': ini('`09Enter # of rings before answering phone (~&1-~&2): `1F', Modem.AnsRings, 1, 8);
      'S': if Modem.AnsRings >= 2 then
        ini('`09Enter ring delay before counter reset (~&1-~&2): `1F', Modem.AnsReset, 1, 30);
      'C':
        begin
          sprint('`07This information is used in door drop files, and can be passed to modem');
          sprint('protocols with the MCI codes ~CI and ~CJ (to replace ~CP for non-standard');
          sprint('ports.  Ensure that this information is correct as entered!');
          nl;
          ini('`09Enter port IRQ (~&1-~&2): `1F', Modem.IRQ, 1, 255);
          inputmain('`09Enter base I/O address: `1F', Modem.Address, ['0'..'9', 'A'..'F'], 0, 4, 1, 0);
        end;
      'T': EditModemResultCodes;
      '!': EditModemDefinitions;
    end;
  until (Key = 'Q') or HangUp;
  if not FromWFC then Assign(F, Config.DataPath + 'MODEM.DAT')
  else Assign(F, Config.DataPath + 'MODEM' + cstrl(Byte(FromWFC)) + '.DAT');
  Rewrite(F);
  Write(F, Modem);
  Close(F);
end;

{ Edit network addresses using sysophead. }
procedure EditNetworkAddresses;
var
  Key: Char;  { Key for EditNetworkAddresses }
  Reserved: Byte;  { Reserved storage }
  Index: Byte;  { Index into NetAddr }
  EntryText: String;  { Entry text from addrstr }
  OldZone, OldNet, OldNode, OldPoint: Word;  { Old zone, old net, old node and old point for EditNetworkAddresses }

  { Compare network addresses. }
  function MatchAddress(Zone, Net: Word): AreaEditorText;
  begin
    if Zone <> 0 then MatchAddress := cstrl(Zone) + ':' + cstrl(Net)
    else MatchAddress := '';
  end;

begin
  Key := #0;
  repeat
    if Key <> '?' then
    begin
      sysophead('Message System Configuration - Network Addresses');
      sprint('`09## ' + mln('Address', 17) + ' MatchAKA NetArea   ## ' +
        mln('Address', 17) + ' MatchAKA NetArea');
      sprint('`09-- ' + replicate('-', 17) + ' ' + replicate('-', 8) +
        ' ' + replicate('-', 8) + '  -- ' + replicate('-', 17) +
        ' ' + replicate('-', 8) + ' ' + replicate('-', 8));
      abort := False;
      for Index := 1 to 10 do
      begin
        with NetworkSettings.NetAddr[Index] do
          sprompt('`0B' + mn(Index, 3) + '`0E' +
            mln(addrstr(Addr.Zone, Addr.Net, Addr.Node, Addr.Point), 17) +
            ' `0D' + mln(MatchAddress(AKAZOne, AKANet), 8) +
            ' `0B' + mln(ReplyNet, 10));
        with NetworkSettings.NetAddr[Index + 10] do
          print('`0B' + mn(Index + 10, 3) + '`0E' +
            mln(addrstr(Addr.Zone, Addr.Net, Addr.Node, Addr.Point), 23) +
            ' ' + '`0D' + mln(MatchAddress(AKAZOne, AKANet), 8) + ' `0B' + ReplyNet);
        if abort then Break;
      end;
    end;
    nl;
    lprompt('`09Network address configuration (?=Help) : `0B');
    onek(Key, 'QDM?'^M);
    nl;
    case Key of
      '?':
        begin
          keyprompt(18, 11, ^M'Redisplay', 'Quit');
          keyprompt(18, 11, 'Delete address', 'Modify address');
        end;
      'D':
        if iniq('`09Delete which address (~&1-~&2): `0B', Index, 1, 20) then
          with NetworkSettings.NetAddr[Index] do
          begin
            Addr.Zone := 0;
            Addr.Net := 0;
            Addr.Node := 0;
            Addr.Point := 0;
            AKAZone := 0;
            AKANet := 0;
            ReplyNet := '';
          end;
      'M':
        if iniq('`09Modify which address (~&1-~&2): `0B', Index, 1, 20) then
        begin
          with NetworkSettings.NetAddr[Index] do
            repeat
              nl;
              printopt('1. Network Address   ', addrstr(Addr.Zone, Addr.Net, Addr.Node, Addr.Point));
              printopt('2. Match dest AKA    ', MatchAddress(AKAZone, AKANet));
              printopt('3. Netmail area      ', ReplyNet);
              getselection(Key, '123Q');
              case Key of
                '1':
                  begin
                    EntryText := addrstr(Addr.Zone, Addr.Net, Addr.Node, Addr.Point);
                    inputmain('~SM`09Enter address (zone:net/node.point): `1F', EntryText,
                      ['.', '/', '0'..'9', ':'], 0, 25, 0, 0);
                    if EntryText <> '' then
                    begin
                      OldZone := Addr.Zone;
                      OldNet := Addr.Net;
                      OldNode := Addr.Node;
                      OldPoint := Addr.Point;
                      if parseaddr(EntryText, Addr.Zone, Addr.Net, Addr.Node, Addr.Point) then
                      begin
                        if Addr.Zone = 0 then
                        begin
                          Addr.Net := 0;
                          Addr.Node := 0;
                          Addr.Point := 0;
                        end;
                      end
                      else
                      begin
                        Addr.Zone := OldZone;
                        Addr.Net := OldNet;
                        Addr.Node := OldNode;
                        Addr.Point := OldPoint;
                      end;
                    end;
                  end;
                '2':
                  begin
                    EntryText := cstrl(AKAZone) + ':' + cstrl(AKANet);
                    inputmain('~SM`09Enter AKA matching Zone:Net (Zone:0 matches Zone only): `1F',
                      EntryText, ['0'..'9', ':'], 0, 11, 0, 0);
                    EntryText := EntryText + '/0.0';
                    if parseaddr(EntryText, AKAZone, AKANet, OldNode, OldPoint) then ;
                  end;
                '3':
                  begin
                    EntryText := ReplyNet;
                    inputset('`09Enter netmail area for AKA: `1F', EntryText, 8, DosNameChars);
                    nl;
                    if EntryText = '' then ReplyNet := ''
                    else
                    begin
                      OldZone := FindAreaIdx(EntryText, True, False);
                      if OldZone >= 0 then
                      begin
                        OldNet := board;
                        loadboard(OldZone);
                        if CurrentMsgArea.MBType = mNetmail then
                        begin
                          sprint('`07Selected area: `0E' + CurrentMsgArea.Name);
                          if pynq('`0CUse this? [~&Y]: `0B', True) then ReplyNet := EntryText;
                        end
                        else pausemsg('Message area must be netmail.');
                        loadboard(OldNet);
                      end
                      else pausemsg('Message area does not exist.');
                    end;
                  end;
              end;
            until (Key = 'Q') or HangUp;
          Key := '!';
        end;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Edit message defaults and update NetworkSettings.AreaFormat. }
procedure EditMessageDefaults;
var
  Key: Char;  { Key for EditMessageDefaults }
  Index, PreviousArea: Integer;  { Index and previous area for EditMessageDefaults }
  OldOrigin: String[100];  { Old origin for EditMessageDefaults }
begin
  repeat
    sysophead('Message System Configuration - Default Area Setup');
    printopt('A. Area format    ', msgformat(NetworkSettings.AreaFormat));
    printopt('B. Message path   ', qstr(Config.MsgPath));
    printopt('C. Reading ACS    ', qstr(NetworkSettings.ReadACS));
    printopt('D. Posting ACS    ', qstr(NetworkSettings.PostACS));
    printopt('E. SysOp ACS      ', qstr(NetworkSettings.SysOpACS));
    printopt('F. Scan type      ', scantype(NetworkSettings.AreaScan));
    with NetworkSettings.NetAddr[NetworkSettings.DefAddr].Addr do
      printopt('G. Mail address   ', addrstr(Zone, Net, Node, Point));
    printopt('H. Origin line    ', qstr(NetworkSettings.origin));
    nl;
    printopt('I. Kludge lines   ',
      mln(colorname(NetworkSettings.Kludge_Color), 30) +
      colorcode(NetworkSettings.Kludge_Color) + '@PID: Telegard ' + BBSVersionText);
    printopt('J. Quoted text    ',
      mln(colorname(NetworkSettings.Quote_Color), 30) +
      colorcode(NetworkSettings.Quote_Color) + ' > Quoted text');
    printopt('K. Message text   ',
      mln(colorname(NetworkSettings.Text_Color), 30) +
      colorcode(NetworkSettings.Text_Color) + 'Message text');
    printopt('L. Tear lines     ',
      mln(colorname(NetworkSettings.Tear_Color), 30) +
      colorcode(NetworkSettings.Tear_Color) + '---');
    printopt('M. Origin lines   ',
      mln(colorname(NetworkSettings.Origin_Color), 30) +
      colorcode(NetworkSettings.Origin_Color) + ' * Origin: XXXXX (9:999/999)');
    printopt('U. Update colours', '');
    getselection(Key, 'QABCDEFGHIJKLMU');
    case Key of
      'A': NetworkSettings.AreaFormat := (NetworkSettings.AreaFormat mod 2) + 1;
      'B': inputpath('`07Enter default message path:~SM`09:`1F', Config.MsgPath, 75, True);
      'C': inputdefault('`07Enter read message ACS:~SM`09:`1F', NetworkSettings.ReadACS);
      'D': inputdefault('`07Enter post message ACS:~SM`09:`1F', NetworkSettings.PostACS);
      'E': inputdefault('`07Enter SysOp ACS:~SM`09:`1F', NetworkSettings.SysOpACS);
      'F': NetworkSettings.AreaScan := (NetworkSettings.AreaScan + 1) mod 3;
      'G': getaddr(NetworkSettings.DefAddr);
      'H':
        begin
          OldOrigin := NetworkSettings.origin;
          input('`09Enter default origin line: `1F', NetworkSettings.origin, 50, 0, 0);
          nl;
          if NetworkSettings.origin <> OldOrigin then
            if pynq('`0CUpdate all message area origin lines? [~&Y]: `0B', False) then
            begin
              Index := 0;
              PreviousArea := board;
              OpenFile(MsgAreaFile, 66, SizeOf(MAreaRec));
              while not Eof(MsgAreaFile) do
              begin
                Seek(MsgAreaFile, Index);
                Read(MsgAreaFile, CurrentMsgArea);
                CurrentMsgArea.Origin := NetworkSettings.origin;
                Seek(MsgAreaFile, Index);
                Write(MsgAreaFile, CurrentMsgArea);
                Inc(Index);
              end;
              Close(MsgAreaFile);
              loadboard(PreviousArea);
            end;
        end;
      'I': inputcolor('`07Enter kludge line colour:', NetworkSettings.Kludge_Color);
      'J': inputcolor('`07Enter quoted line colour:', NetworkSettings.Quote_Color);
      'K': inputcolor('`07Enter text line colour:', NetworkSettings.Text_Color);
      'L': inputcolor('`07Enter tear line colour:', NetworkSettings.Tear_Color);
      'M': inputcolor('`07Enter origin line colour:', NetworkSettings.Origin_Color);
      'U': if pynq('`0CUpdate all message area colours? [~&Y]: `0B', False) then
        begin
          Index := 0;
          PreviousArea := board;
          OpenFile(MsgAreaFile, 66, SizeOf(MAreaRec));
          while not Eof(MsgAreaFile) do
          begin
            Seek(MsgAreaFile, Index);
            Read(MsgAreaFile, CurrentMsgArea);
            CurrentMsgArea.Kludge_Color := NetworkSettings.Kludge_Color;
            CurrentMsgArea.Quote_Color := NetworkSettings.Quote_Color;
            CurrentMsgArea.Tear_Color := NetworkSettings.Tear_Color;
            CurrentMsgArea.Text_Color := NetworkSettings.Text_Color;
            CurrentMsgArea.Origin_Color := NetworkSettings.Origin_Color;
            Seek(MsgAreaFile, Index);
            Write(MsgAreaFile, CurrentMsgArea);
            Inc(Index);
          end;
          Close(MsgAreaFile);
          loadboard(PreviousArea);
        end;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Edit message access using sysophead. }
procedure EditMessageAccess;
var
  Key: Char;  { Key for EditMessageAccess }
begin
  repeat
    sysophead('Message System Configuration - Access Setup');
    printopt('A. Write public     ', qstr(Config.normpubpost));
    printopt('B. Write private    ', qstr(Config.normprivpost));
    printopt('C. Write netmail    ', qstr(Config.normnetpost));
    printopt('D. Write pub&anon   ', qstr(Config.anonpubpost));
    printopt('E. Write pvt&anon   ', qstr(Config.anonprivpost));
    printopt('F. Write CC: mail   ', qstr(Config.ccmail));
    printopt('G. Confirm req      ', qstr(Config.creq));
    printopt('H. Normal attach    ', qstr(Config.fileattach));
    printopt('I. Netmail attach   ', qstr(Config.fileattachnet));
    printopt('J. Cross posting    ', qstr(Config.crosspost));
    getselection(Key, 'QABCDEFGHIJ');
    case Key of
      'A': inputdefault('`07Enter write public message ACS:~SM`09:`1F', Config.normpubpost);
      'B': inputdefault('`07Enter write private message ACS:~SM`09:`1F', Config.normprivpost);
      'C': inputdefault('`07Enter write netmail message ACS:~SM`09:`1F', Config.normnetpost);
      'D': inputdefault('`07Enter write public annonymous message ACS:~SM`09:`1F', Config.anonpubpost);
      'E': inputdefault('`07Enter write private annonymous message ACS:~SM`09:`1F', Config.anonprivpost);
      'F': inputdefault('`07Enter carbon copy (cc:) mail ACS:~SM`09:`1F', Config.ccmail);
      'G': inputdefault('`07Enter request confirmation receipt ACS:~SM`09:`1F', Config.creq);
      'H': inputdefault('`07Enter normal file attach ACS:~SM`09:`1F', Config.fileattach);
      'I': inputdefault('`07Enter netmail file attach ACS:~SM`09:`1F', Config.fileattachnet);
      'J': inputdefault('`07Enter cross posting ACS:~SM`09:`1F', Config.crosspost);
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update Key and Config.NetConfirm during pofido. }
procedure pofido;
var
  Reserved: NetAddress;  { Reserved storage }
  Key: Char;  { Key for pofido }
  EntryText: String[80];  { Entry text for pofido }

  { Evaluate GateAddress using NetworkSettings and UUCPGate. }
  function GateAddress: String;
  begin
    if NetworkSettings.UUCPGate.Zone = 0 then GateAddress := LangStr(14)
    else
      with NetworkSettings.UUCPGate do GateAddress := addrstr(Zone, Net, Node, Point);
  end;

  { Return Flags. }
  function NetmailStatus: String;
  var
    Flags: String[25];  { Flags for NetmailStatus }
  begin
    Flags := '';
    if nhold in NetworkSettings.Flags then Flags := 'Hold ';
    if ncrash in NetworkSettings.Flags then Flags := Flags + 'Crash ';
    if nkill in NetworkSettings.Flags then Flags := Flags + 'Kill';
    NetmailStatus := Flags;
  end;

  { Toggle network flag using Include. }
  procedure ToggleNetworkFlag(Flag: NetFlags);
  begin
    if Flag in NetworkSettings.Flags then Exclude(NetworkSettings.Flags, Flag)
    else Include(NetworkSettings.Flags, Flag);
  end;

begin
  OpenFile(NetworkFile, 64, SizeOf(NetworkRec));
  Read(NetworkFile, NetworkSettings);
  Close(NetworkFile);
  repeat
    sysophead('Message System Configuration');
    printopt('A. Define system addresses', '');
    printopt('B. Default area configuration', '');
    printopt('C. User access configuration', '');
    nl;
    printopt2(39, 'D. Netmail status     ', NetmailStatus,
      'J. Upload messages    ', yesno(Config.MsgUploads));
    printopt2(39, 'E. Hold all netmail   ', syn(nholduser in NetworkSettings.Flags),
      'K. Userlist lookup    ', yesno(Config.EmailList));
    printopt2(39, 'F. UUCP email gate    ', GateAddress,
      'L. Nodelist lookup    ', yesno(Config.NodeLookup));
    printopt2(39, 'G. Antiquated UUCP    ', syn(Config.AntiqueUUCP),
      'M. SmartQuote         ', yesno(Config.SmartQuote));
    printopt2(39, 'H. Honour RRQ         ', syn(Config.NetConfirm),
      'N. QuickQuote         ', yesno(Config.QuickQuote));
    printopt2(39, 'I. Space to post      ', cstrl(Config.MinSpaceForPost) + 'K',
      'O. Confirm FSE Save   ', yesno(Config.CheckFSESave));
    nl;
    printopt('P. Nodelist path   ', 'Version 6, ' + qstr(NetworkSettings.nodepath));
    printopt('R. Write logging   ', aonoff(Config.WriteScanLog = '', LangStr(14), Config.WriteScanLog));
    getselection(Key, 'QABCDEFGHIJKLMNOPR');
    case Key of
      'A': EditNetworkAddresses;
      'B': EditMessageDefaults;
      'C': EditMessageAccess;
      'D':
        begin
          repeat
            printopt('1. Hold        ', syn(nhold in NetworkSettings.Flags));
            printopt('2. Crash       ', syn(ncrash in NetworkSettings.Flags));
            printopt('3. Kill/Sent   ', syn(nkill in NetworkSettings.Flags));
            getselection(Key, 'Q123'^M);
            if Key = '1' then ToggleNetworkFlag(nhold)
            else if Key = '2' then ToggleNetworkFlag(ncrash)
            else if Key = '3' then ToggleNetworkFlag(nkill);
          until (Key = 'Q') or HangUp;
          Key := #0;
        end;
      'E': ToggleNetworkFlag(nholduser);
      'H': Config.NetConfirm := not Config.NetConfirm;
      'F':
        if pynq('`0CEnable automated UUCP gating? [~&Y]: `0B', True) then
        begin
          EntryText := '';
          inputmain('~SM`09Enter UUCP gating address (zone:net/node.point): `1F', EntryText,
            ['.', '/', '0'..'9', ':'], 0, 25, 0, 0);
          if EntryText <> '' then
            with NetworkSettings.UUCPGate do
              if parseaddr(EntryText, Zone, Net, Node, Point) then ;
        end
        else NetworkSettings.UUCPGate.Zone := 0;
      'G': Config.AntiqueUUCP := not Config.AntiqueUUCP;
      'I': inw('`09Enter minimum drive space (K) for post (1-65535): `1F',
        Integer(Config.MinSpaceForPost), 1, -1);
      'J': Config.MsgUploads := not Config.MsgUploads;
      'K': Config.EmailList := not Config.EmailList;
      'L': Config.NodeLookup := not Config.NodeLookup;
      'M': Config.SmartQuote := not Config.SmartQuote;
      'N': Config.QuickQuote := not Config.QuickQuote;
      'O': Config.CheckFSESave := not Config.CheckFSESave;
      'P': inputpath('`09Enter nodelist path: `1F', NetworkSettings.nodepath, 40, True);
      'R':
        if pynq('`0CEnable message write log (ECHOMAIL/NETMAIL.JAM)? [~&Y]: `0B', True) then
          inputpath('~SM`09Enter write logging path (ECHOMAIL/NETMAIL.JAM):~SM:`1F', Config.WriteScanLog, 40, True)
        else Config.WriteScanLog := '';
    end;
  until (Key = 'Q') or HangUp;
  OpenFile(NetworkFile, 65, SizeOf(NetworkRec));
  Write(NetworkFile, NetworkSettings);
  Close(NetworkFile);
end;

{ Update Config.OpenSystem and PreviousLevel during ponewauto. }
procedure ponewauto;
var
  Key, PreviousLevel: Char;  { Key and previous level for ponewauto }
begin
  repeat
    sysophead('New User Applicant Configuration');
    printopt2(41, 'A. Open system       ', syn(Config.OpenSystem),
      'M. Date of birth     ', syn(Config.DOB));
    printopt2(41, 'B. New User level    ', Config.NewUserLevel,
      'N. Random password   ', syn(Config.AutoPassword));
    printopt2(41, 'C. Application to    ', aonoff(Config.NewApp <> '',
      Config.NewApp, 'Disabled'), 'O. ANSI              ', ayn(Config.ANSI));
    printopt2(41, 'D. IEMSI new users   ', syn(Config.NewIEMSI),
      'P. Avatar            ', ayn(Config.Avatar));
    printopt2(41, 'E. Language          ', aonoff(Config.Language <> '',
      Config.Language, 'Ask'), 'R. Clear screen      ', ayn(Config.ClrScr));
    printopt2(41, 'F. Date format       ', aonoff(Config.DateFmt <> 0,
      ndatefmt(Config.DateFmt - 1), 'Ask'), 'S. Screen pauses     ', ayn(Config.Pause));
    printopt2(41, 'G. Mail address      ', syn(Config.MailAddress),
      'T. Hotkeys           ', ayn(Config.HotKeys));
    printopt2(41, 'H. Geographic area   ', CountryPrompts[Config.CountryInput],
      'U. FSE usage         ', ayn(Config.FSE));
    printopt2(41, 'I. Gender            ', syn(Config.Gender),
      'V. Full-line input   ', ayn(Config.FLInput));
    printopt2(41, 'J. Data phone        ', syn(Config.DataPh),
      'W. Page length       ', cstrl(Config.PageLen) + ' lines');
    printopt2(41, 'K. Voice phone       ', syn(Config.VoicePh),
      'X. Line length       ', cstrl(Config.LineLen) + ' columns');
    printopt2(41, 'L. Scan phone #      ', syn(Config.ScanPhone), '', '');
    getselection(Key, 'QABCDEFGHIJKLMNOPRSTUVWX');
    case Key of
      'A': Config.OpenSystem := not Config.OpenSystem;
      'B':
        begin
          PreviousLevel := Config.NewUserLevel;
          listlevels;
          lprompt('~SM`09Default new user level: `0B');
          onek(Config.NewUserLevel, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
          ReadValidationLevel(Config.NewUserLevel);
          if CurrentLevel.Desc = '' then Config.NewUserLevel := PreviousLevel;
        end;
      'C': input('`09Enter new user application mailee: `1F', Config.NewApp, 35, 0, 0);
      'D': Config.NewIEMSI := not Config.NewIEMSI;
      'E': inputset('`09Enter default language (blank=ask): `1F', Config.Language, 8, DosNameChars);
      'F': Config.DateFmt := (Config.DateFmt + 1) mod 4;
      'G': Config.MailAddress := not Config.MailAddress;
      'H': Config.CountryInput := (Config.CountryInput + 1) mod 4;
      'I': Config.Gender := not Config.Gender;
      'J': Config.DataPh := not Config.DataPh;
      'K': Config.VoicePh := not Config.VoicePh;
      'L': Config.ScanPhone := not Config.ScanPhone;
      'M': Config.DOB := not Config.DOB;
      'N': Config.AutoPassword := not Config.AutoPassword;
      'O': cycleayn(Config.ANSI);
      'P': cycleayn(Config.Avatar);
      'R': cycleayn(Config.ClrScr);
      'S': cycleayn(Config.Pause);
      'T': cycleayn(Config.HotKeys);
      'U': cycleayn(Config.FSE);
      'V': cycleayn(Config.FLInput);
      'W': ini('`09Enter default page length  (~&1-~&2): `1F', Config.PageLen, 10, 50);
      'X': ini('`09Enter default screen width (~&1-~&2): `1F', Config.LineLen, 40, 120);
    end;
  until (Key = 'Q') or HangUp;
end;

{ Call sysophead and printopt from pofile. }
procedure pofile;
var
  Key: Char;  { Key for pofile }
begin
  repeat
    sysophead('Path Configuration');
    printopt('A. System data files      ', qstr(Config.DataPath));
    printopt('B. Default text path      ', qstr(Config.TextPath));
    printopt('C. Default message path   ', qstr(Config.MsgPath));
    printopt('D. Default file path      ', qstr(Config.FilePath));
    printopt('E. Default menu path      ', qstr(Config.MenuPath));
    printopt('F. Language files         ', qstr(Config.LangPath));
    printopt('G. Log/capture files      ', qstr(Config.LogsPath));
    printopt('H. Semaphore storage      ', qstr(Config.Semaphore));
    printopt('I. Swap shell storage     ', qstr(Config.SwapPath));
    printopt('J. File attach storage    ', qstr(Config.AttachPath));
    printopt('K. Archive utilities      ', qstr(Config.ArcPath));
    printopt('L. Protocol drivers       ', qstr(Config.ProtPath));
    getselection(Key, 'QABCDEFGHIJKL');
    case Key of
      'A': inputpath('`07Enter system data path:~SM`09:`1F', Config.DataPath, 75, True);
      'B': inputpath('`07Enter default text path:~SM`09:`1F', Config.TextPath, 75, True);
      'C': inputpath('`07Enter default message path:~SM`09:`1F', Config.MsgPath, 75, True);
      'D': inputpath('`07Enter default file path:~SM`09:`1F', Config.FilePath, 75, True);
      'E': inputpath('`07Enter default menu path:~SM`09:`1F', Config.MenuPath, 75, True);
      'F': inputpath('`07Enter language path:~SM`09:`1F', Config.LangPath, 75, True);
      'G': inputpath('`07Enter trap/log/chat path:~SM`09:`1F', Config.LogsPath, 75, True);
      'H': inputpath('`07Enter semaphore path:~SM`09:`1F', Config.Semaphore, 75, True);
      'I': inputpath('`07Enter swap shell path:~SM`09:`1F', Config.SwapPath, 75, True);
      'J': inputpath('`07Enter file attach path:~SM`09:`1F', Config.AttachPath, 75, True);
      'K': inputpath('`07Enter archive utilities path:~SM`09:`1F', Config.ArcPath, 40, True);
      'L': inputpath('`07Enter protocol utilities path:~SM`09:`1F', Config.ProtPath, 40, True);
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update Config.QWKExtCtrl during poqwk. }
procedure poqwk;
var
  Unused: Integer;
  Key: Char;  { Key for poqwk }
  Reserved: array[1..3] of Byte;  { Reserved storage }
  ReservedByte: Byte;  { Reserved storage }
begin
  repeat
    sysophead('QWK Offline Mail Configuration');
    printopt('A. Packet name           ', Config.QWKPktName);
    printopt('B. Max messages to DL    ', aonoff(Config.QWKMaxMsgs = 0,
      'Unlimited', cstrl(Config.QWKMaxMsgs) + ' msgs'));
    printopt('C. Long CONTROL.DAT      ', syn(Config.QWKExtCtrl));
    printopt('D. Default archiver      ', Config.QWKArc);
    printopt('E. Include news          ', ayn(Config.QWKNews));
    printopt('F. Include welcome       ', ayn(Config.QWKWelcome));
    printopt('G. Include goodbye       ', ayn(Config.QWKGoodbye));
    printopt('H. Include new files     ', ayn(Config.QWKNewFiles));
    printopt('I. Include SESSION.TXT   ', ayn(Config.QWKSession));
    printopt('J. Welcome bulletin      ', Config.QWKWelcomeFile);
    printopt('K. News bulletin         ', Config.QWKNewsFile);
    printopt('L. Goodbye bulletin      ', Config.QWKGoodbyeFile);
    printopt('M. News generator        ', qstr(Config.QWKNewsGen));
    printopt('N. Newfiles generator    ', qstr(Config.QWKFilesGen));
    printopt('O. Local QWK DL path     ', qstr(Config.QWKLocalDLPath));
    printopt('P. Local REP UL path     ', qstr(Config.QWKLocalULPath));
    getselection(Key, 'QABCDEFGHIJKLMNOP');
    case Key of
      'A': inputset('`09Enter QWK packet name: `1F', Config.QWKPktName, 8, DosNameChars);
      'B': inw('`09Enter maximum messages in packet (0-65535,0=unlimited): `1F',
        Integer(Config.QWKMaxMsgs), 0, -1);
      'C': Config.QWKExtCtrl := pynq('`0CUse extended (long) CONTROL.DAT file? [~&Y]: `0B', True);
      'D': input('`09Enter default archiver: `1F', Config.QWKArc, 3, 1, 0);
      'E': cycleayn(Config.QWKNews);
      'F': cycleayn(Config.QWKWelcome);
      'G': cycleayn(Config.QWKGoodbye);
      'H': cycleayn(Config.QWKNewFiles);
      'I': cycleayn(Config.QWKSession);
      'J': inputset('`09Enter BBS welcome file: `1F', Config.QWKWelcomeFile, 8, DosNameChars);
      'K': inputset('`09Enter BBS news file: `1F', Config.QWKNewsFile, 8, DosNameChars);
      'L': inputset('`09Enter BBS goodbye file: `1F', Config.QWKGoodbyeFile, 8, DosNameChars);
      'M': input('`07Enter news generator command (blank=none):~SM`09:`1F', Config.QWKNewsGen, 60, 0, 0);
      'N': input('`07Enter new files generator command (blank=none):~SM`09:`1F', Config.QWKFilesGen, 60, 0, 0);
      'O': inputpath('`09Enter local QWK download: `1F', Config.QWKLocalDLPath, 40, True);
      'P': inputpath('`09Enter local REP upload: `1F', Config.QWKLocalULPath, 40, True);
    end;
  until (Key = 'Q') or HangUp;
end;

{ Edit validation level and update NextLevel. }
procedure EditValidationLevel(Level: Char);
var
  NextLevel, Key: Char;  { Next level and key for EditValidationLevel }
  Description: String[50];  { Description for EditValidationLevel }
begin
  ReadValidationLevel(Level);
  repeat
    sysophead('Validation Level Configuration - Editing Level ' + Level);
    printopt('A. Security       ', cstrl(CurrentLevel.SL));
    printopt('B. Description    ', CurrentLevel.Desc);
    printopt('C. Flags 1        ', arflags(CurrentLevel.Flags1));
    printopt('D. Flags 2        ', arflags(CurrentLevel.Flags2));
    printopt('E. Restrictions   ', acflags(CurrentLevel.AC));
    printopt('F. +Filepoints    ', cstrl(CurrentLevel.AddFP));
    printopt('G. +Netcredit     ', cstrl(CurrentLevel.AddCredit));
    printopt('H. +Timebank      ', cstrl(CurrentLevel.AddTB));
    printopt('I. Expiry time    ', aonoff(CurrentLevel.ExpireDay > 0,
      cstrl(CurrentLevel.ExpireDay) + ' days', 'Never'));
    printopt('J. To level       ', aonoff(CurrentLevel.ExpireDay > 0,
      aonoff(CurrentLevel.ToLevel = '!', 'Delete', CurrentLevel.ToLevel), 'N/A'));
    getselection(Key, 'QABCDEFGHIJ[]'^M);
    case Key of
      'Q': WriteValidationLevel(Level);
      ']':
        begin
          NextLevel := Level;
          WriteValidationLevel(Level);
          repeat
            NextLevel := Chr(Ord(NextLevel) + 1);
            if NextLevel > 'Z' then NextLevel := 'A';
            ReadValidationLevel(NextLevel);
          until (CurrentLevel.Desc <> '') or (NextLevel = Level);
          Level := NextLevel;
        end;
      '[':
        begin
          NextLevel := Level;
          WriteValidationLevel(Level);
          repeat
            NextLevel := Chr(Ord(NextLevel) - 1);
            if NextLevel < 'A' then NextLevel := 'Z';
            ReadValidationLevel(NextLevel);
          until (CurrentLevel.Desc <> '') or (NextLevel = Level);
          Level := NextLevel;
        end;
      'A': ini('`09Enter security level (~&1-~&2): `1F', CurrentLevel.SL, 0, 255);
      'B':
        begin
          Description := CurrentLevel.Desc;
          input('`09Enter level description: `1F', Description, 50, 0, 0);
          if Description <> '' then CurrentLevel.Desc := Description;
        end;
      'C': inputar(CurrentLevel.Flags1);
      'D': inputar(CurrentLevel.Flags2);
      'E': inputac(CurrentLevel.AC);
      'F': inw('`09Enter file point bonus (0-65535): `1F', Integer(CurrentLevel.AddFP), 0, -1);
      'G': inw('`09Enter netmail credit bonus (0-65535): `1F', Integer(CurrentLevel.AddCredit), 0, -1);
      'H': inw('`09Enter timebank deposit bonus (0-65535): `1F', Integer(CurrentLevel.AddTB), 0, -1);
      'I': inw('`09Enter expiry days (0-65535,0=never): `1F', Integer(CurrentLevel.ExpireDay), 0, -1);
      'J':
        begin
          lprompt('`09Enter expiry level (A-Z,!=Delete): `0B');
          onek(CurrentLevel.ToLevel, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ!');
        end;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update Key and abort during poslsettings. }
procedure poslsettings;
var
  Key, FromLevel, ToLevel: Char;  { Key, from level and to level for poslsettings }
begin
  Key := ' ';
  repeat
    if Key <> '?' then
    begin
      abort := False;
      sysophead('Validation Level Configuration');
      listlevels;
    end;
    nl;
    lprompt('`09Validition level editor (?=Help) : `0B');
    onek(Key, '?CDIMQ'^M);
    nl;
    case Key of
      '?':
        begin
          keyprompt(18, 11, ^M'Redisplay', 'Quit');
          keyprompt(18, 11, 'Copy level', 'Insert level');
          keyprompt(18, 11, 'Delete level', 'Modify level');
        end;
      'C':
        begin
          lprompt('`09Copy which level (A-Z)? `0B');
          onek(FromLevel, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
          case FromLevel of
            'A'..'Z':
              begin
                ReadValidationLevel(FromLevel);
                if CurrentLevel.Desc = '' then pausemsg('Level does not exist.')
                else
                begin
                  lprompt('`09Copy to which level (A-Z)? `0B');
                  onek(ToLevel, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
                  case ToLevel of
                    'A'..'Z':
                      begin
                        ReadValidationLevel(ToLevel);
                        if CurrentLevel.Desc <> '' then pausemsg('Level already exists.')
                        else
                        begin
                          ReadValidationLevel(FromLevel);
                          WriteValidationLevel(ToLevel);
                        end;
                      end;
                  end;
                end;
              end;
          end;
        end;
      'I':
        begin
          lprompt('`09Insert which level (A-Z)? `0B');
          onek(FromLevel, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
          case FromLevel of
            'A'..'Z':
              begin
                ReadValidationLevel(FromLevel);
                if CurrentLevel.Desc <> '' then pausemsg('Level already exists.')
                else
                begin
                  FillChar(CurrentLevel, SizeOf(LevelsRec), 0);
                  CurrentLevel.SL := 25;
                  CurrentLevel.Desc := '<< New Validation Level >>';
                  CurrentLevel.ToLevel := Config.NewUserLevel;
                  WriteValidationLevel(FromLevel);
                end;
              end;
          end;
        end;
      'D':
        begin
          lprompt('`0BDelete which level (A-Z)? `09');
          onek(FromLevel, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
          case FromLevel of
            'A'..'Z':
              begin
                ReadValidationLevel(FromLevel);
                if CurrentLevel.Desc = '' then pausemsg('Level does not exist.')
                else
                begin
                  nl;
                  sprint('`07Selected level: `0E' + CurrentLevel.Desc);
                  if pynq('`0CDelete this? [~&Y]: `0B', False) then
                  begin
                    CurrentLevel.Desc := '';
                    WriteValidationLevel(FromLevel);
                  end;
                end;
              end;
          end;
        end;
      'M':
        begin
          lprompt('`09Modify which level (A-Z)? `0B');
          onek(FromLevel, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
          case FromLevel of
            'A'..'Z':
              begin
                ReadValidationLevel(FromLevel);
                if CurrentLevel.Desc = '' then pausemsg('Level does not exist.')
                else EditValidationLevel(FromLevel);
              end;
          end;
        end;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update Changed during pomacros. }
procedure pomacros;
var
  I: Integer;
  Key: Char;  { Key for pomacros }
  Changed: Boolean;  { Tracks pending edits }
  Unused: Byte;
begin
  Changed := False;
  repeat
    sysophead('SysOp Macro Configuration');
    for I := 1 to 10 do
    begin
      sprompt('`07' + MacroKeys[I] + '. F' + mn(I, 2) + ' : ');
      showmacro(SysOpMacros.Macro[I]);
    end;
    getselection(Key, 'Q01234567890');
    I := Pos(Key, MacroKeys);
    if I > 0 then
    begin
      clearparams;
      setparam(1, 'F' + cstrl(I));
      setparam(2, 'CTRL-Z');
      inmacro(SysOpMacros.Macro[I], 120, #26, Changed);
    end;
  until (Key = 'Q') or HangUp;
  if Changed then
  begin
    OpenFile(SysopMacroFile, 65, SizeOf(SMacroRec));
    Write(SysopMacroFile, SysOpMacros);
    Close(SysopMacroFile);
  end;
end;

end.
