{ Telegard startup, error handling and main loop. }
program Telegard;

{$A+,B+,F+,G-,I+,O+,R-,S-,V-}
{$M 35000,0,208000}

uses
  CRT, DOS, OVERLAY, FOSSIL, TIMEJUNK, COMMON, BASECODE, BBSUTIL,
  DOSFILE, FILEEDIT, FILETAG, MAILREAD, MENUS, MISCX, QWK, SYSOP11, WFCMENU,
  INITP, UNPACK, INIT, NEWUSERS, LOGON1;

{$O LOGON1}
{$O NEWUSERS}
{$O INIT}
{$O UNPACK}
{$O INITP}
{$O COMMON1}
{$O COMMON2}
{$O WFCMENU}
{$O COMMON3}
{$O FILEUTIL}
{$O SQUISH}
{$O FILEQUE}
{$O SCRIPT}
{$O SYSOP7}
{$O SHORTMSG}
{$O MISCX}
{$O MENUS2}
{$O FILETEST}
{$O SYSOP2}
{$O NODEEDIT}
{$O SYSOP10}
{$O SYSOP1}
{$O LANGEDIT}
{$O SYSOP9}
{$O SYSOP6}
{$O GROUPED}
{$O ARCEDIT}
{$O SYSOPCFG}
{$O SYSOP8}
{$O DEFIMPRT}
{$O AUTOMSG}
{$O EMAIL}
{$O MAIL3}
{$O SYSOP3}
{$O QWK}
{$O SYSOP21}
{$O MAILREAD}
{$O MAILWRIT}
{$O FILETAG}
{$O FILEEDIT}
{$O FILE1}
{$O SYSOP11}
{$O ARCVIEW}
{$O MISC1}
{$O MSGKLUDG}
{$O GROUPS}
{$O DOORS}
{$O MSGBASE}
{$O CRC32}
{$O NODELIST}
{$O CUSER}
{$O LANGUAGE}
{$O PROTLIST}
{$O JAM}
{$O FILECOPY}
{$O DOSFILE}
{$O MSGCTRL}
{$O LOGON2}

const
  VersionMajor = 3;
  VersionMinor = 1;
  VersionID = 769;
  OverlayBuffer = 75000;
  OverlayRetry = 25000;
  ErrorDateFormat = '%m/%d/%Y %h:%n:%s';

var
  StartupVideoMode: Word;  { Startup video mode in TELEGARD }
  ExitSave: Pointer;  { Pointer to exit save storage }
  ConfigMissing, ExecuteFirst: Boolean;  { Config missing and execute first flag }
  NextCommand, Command: String;  { Next command and command }
  Index, ParamIndex: Integer;  { Index and param index }
  Handled, HangUpOnExit: Boolean;  { Handled and hang up on exit flag }

{ Evaluate HeapFailure for TELEGARD. }
function HeapFailure(Size: Word): Integer;
begin
  HeapFailure := 1;
end;

{ Access ERR.LOG. }
procedure ErrorHandle;
const
  LogTitle = '                       Telegard Runtime Error Log File';
  LogHeaderMiddle = 'position at time of error.  You may delete this file periodically with no harm';
  CriticalErrFile = 'CRITICAL.ERR';
var
  ErrorLog: Text;  { File opened using DataDir }
  Marker: File;  { File opened using CriticalErrFile }
  SessionText: String[80];  { Session text for ErrorHandle }
  PositionText: String[9];  { Position text from HexWord }
  Reserved: array[1..2] of Word;  { Reserved storage }
  FileError: Integer;  { File error for ErrorHandle }
  ErrorTime: LongInt;  { Error time for ErrorHandle }
  ReservedTail: Word;  { Reserved storage }
  ReservedFlag: Byte;  { Reserved storage }

  { Update Value for ErrorHandle. }
  function HexWord(Value: Word): String;
  const
    Digits = '0123456789ABCDEF';
  var
    Index: Integer;
    S: String[4];
  begin
    S := '';
    for Index := 1 to 4 do
    begin
      S := Copy(Digits, (Value and $F) + 1, 1) + S;
      Value := (Value shr 4) and $0FFF;
    end;
    HexWord := S;
  end;

begin
  ExitProc := ExitSave;
  if ErrorAddr <> nil then
  begin
    {$I-}
    ChDir(StartDir);
    { Load the far return address as a pair of words. }
    asm
      mov ax, ds
      push ax
      mov di, offset ErrorAddr
      pop es
      mov ax, es:[di]
      mov dx, es:[di+2]
      mov word ptr ErrorTime, ax
      mov word ptr ErrorTime+2, dx
    end;
    PositionText := HexWord((ErrorTime shr 16) and $FFFF) + ':' +
      HexWord(ErrorTime and $FFFF);
    ErrorTime := ltime;
    sl1('`0C*>> Runtime error ' + cstrl(ExitCode) +
      ' at ' + PositionText + ' on ' + FormatTimeStamp(ErrorDateFormat, ErrorTime) + ' <<*`07');
    OpenSysOpLog;

    {$I-}
    if TextRec(TrapFile).Mode = fmOutput then
    begin
      WriteLn(TrapFile, '*>> Runtime error ' + cstrl(ExitCode) +
        ' at ' + PositionText + ' on ' + FormatTimeStamp(ErrorDateFormat, ErrorTime) + ' <<*');
      Flush(TrapFile);
      Close(TrapFile);
    end;
    Assign(ErrorLog, DataDir + 'ERR.LOG');
    Append(ErrorLog);
    if IOResult <> 0 then
    begin
      Rewrite(ErrorLog);
      Append(ErrorLog);
      WriteLn(ErrorLog, LogTitle);
      WriteLn(ErrorLog, 'อออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออ');
      WriteLn(ErrorLog, 'Contains screen images at instant of error.  The "ฒ" character shows the cursor');
      WriteLn(ErrorLog, LogHeaderMiddle);
      WriteLn(ErrorLog, 'to the system; it will be recreated when necessary.');
      WriteLn(ErrorLog, 'อออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออออ');
      WriteLn(ErrorLog);
    end;
    WriteLn(ErrorLog);
    WriteLn(ErrorLog, 'ฏ>ฏ RUN-TIME ERROR #' + cstrl(ExitCode) +
      ' at ' + PositionText + ' on ' + FormatTimeStamp(ErrorDateFormat, ErrorTime) +
      '  BBS Ver: ' + BBSVersionText + RegistrationName);
    if useron then
    begin
      if spd <> 'KB' then SessionText := 'at ' + spd + ' bps'
      else SessionText := 'locally';
      WriteLn(ErrorLog, 'ฏ>ฏ User "' + ThisUser.Name + '" was on ' + SessionText);
    end;
    screendump(ErrorLog);
    Close(ErrorLog);
    Assign(Marker, CriticalErrFile);
    Rewrite(Marker, 128);
    Close(Marker);
    SetFAttr(Marker, Hidden);
    FileError := IOResult;
    {$I+}

    update_nodeid(NodeNumber, 1);
    clearparams;
    setparam(1, FormatTimeStamp(ErrorDateFormat, ErrorTime));
    setparam(2, cstrl(ExitCode));
    setparam(3, PositionText);
    lprintn(19);
    term_ready(True);
    remove_port;
    WriteLn('*>> System error ' + cstrl(ExitCode) +
      ' at ' + PositionText + ' on ' + FormatTimeStamp(ErrorDateFormat, ErrorTime) + ' <<*');
    Halt(exiterrors);
  end;
end;

{ Check cpu. }
function checkcpu: Boolean; assembler;
asm
  mov ah, 3
  mov al, 1
  and ah, 1
  and al, 5
  cmp ax, 257
  jne @@failed
  xor ax, $1911
  cmp ax, 6160
  jne @@failed
  mov al, 0
  jmp @@done
@@failed:
  mov al, 1
@@done:
end;

begin
  DirectVideo := False;
  CheckSnow := False;
  GetDir(0, StartDir);
  DataDir := '';
  ConfigDir := '';
  StartupVideoMode := LastMode;
  ConfigMissing := False;
  RegistrationName := '';
  BBSVersionText := cstrl(VersionMajor) + '.' + zeropad(VersionMinor, 2);
  if checkcpu then RunError(204);
  Config.MonoScreen := False;
  NodeNumber := 0;

  lcolor(14);
  WriteLn;
  WriteLn(centre(verline(1), 79));
  WriteLn(centre(verline(2), 79));
  WriteLn;
  lcolor(7);
  case Multitasker of
    0: OperatingEnvironment := 'DOS';
    1: OperatingEnvironment := 'DESQview';
    2: OperatingEnvironment := 'OS/2';
    3: OperatingEnvironment := 'Windows';
  end;
  if (Multitasker = 3) and (DosMajor = 4) then DosVersionText := '95'
  else DosVersionText := cstrl(DosMajor) + '.' + zeropad(DosMinor, 2);
  WriteLn('Operating under ', OperatingEnvironment, ' ', DosVersionText);
  if ShareInstalled then WriteLn('SHARE file-sharing detected');
  if NetInstalled then WriteLn('MSCDEX CD-ROM driver detected');
  if Multitasker = 0 then
    if (Lo(DosVersion) < 3) and (Hi(DosVersion) < 3) then
    begin
      WriteLn;
      WriteLn('++ DOS version 3.30 or later is required!');
      Halt(exiterrors);
    end;

  if ShareInstalled then OvrFileMode := 32;
  OvrInit('TELEGARD.OVR');
  if OvrResult <> OvrOk then
  begin
    WriteLn;
    WriteLn('++ Unable to initialize overlay!');
    Halt(exiterrors);
  end;
  OvrSetBuf(OverlayBuffer);
  OvrSetRetry(OverlayRetry);
  ExitSave := ExitProc;
  ExitProc := @ErrorHandle;
  HeapError := @HeapFailure;

  CheckSnow := True;
  DirectVideo := False;
  useron := False;
  CurrentUserNum := 0;
  ConfigDir := GetEnv('TELEGARD');
  if ConfigDir[Length(ConfigDir)] <> '\' then ConfigDir := ConfigDir + '\';
  if ConfigDir = '\' then Assign(ConfigFile, StartDir + '\CONFIG.TG')
  else
  begin
    Assign(ConfigFile, ConfigDir + 'CONFIG.TG');
    WriteLn('Using environment path "' + ConfigDir + '" (TELEGARD=)');
  end;

  {$I-}
  OpenFile(ConfigFile, 64, SizeOf(ConfigRec));
  case IOResult of
    0:
      begin
        Read(ConfigFile, Config);
        if IOResult <> 0 then
        begin
          {$I+}
          WriteLn;
          WriteLn('++ Error reading from CONFIG.TG file.  Please check for possible problems:');
          WriteLn('       1. Stop all other active processes (perhaps an OS-file-system lock)');
          WriteLn('       2. Try rebooting (perhaps an OS-file-system problem)');
          WriteLn('       3. Replace from a system backup (perhaps damaged)');
          WriteLn('       4. Recent TELEGARD revision update (failed to run conversion?)');
          WriteLn('       5. Delete and re-install (last resort -- make backups!)');
          Close(ConfigFile);
          Halt(exiterrors);
        end;
        Close(ConfigFile);
      end;
    2: ConfigMissing := True;
    else
      begin
        WriteLn;
        WriteLn('*!* Unable to open CONFIG.TG file!');
        Halt(exiterrors);
      end;
  end;

  if (not ConfigMissing) and Config.UseEMS then
  begin
    OvrInitEMS;
    case OvrResult of
      -5: WriteLn('Unable to find EMS driver for overlay!');
      -6: WriteLn('Not enough free EMS memory for overlay!');
    end;
  end;
  WriteLn;
  DataDir := Config.LogsPath;
  if Config.MultiNode then
  begin
    RegistrationName := RegistrationName + DecodeName('3GA"Ýqm');
    if not ShareInstalled then
    begin
      WriteLn('*!* SHARE is required for multinode environment!');
      Halt(exiterrors);
    end;
  end;
  if ConfigMissing then Init.install;

  if allcaps(ParamStr(1)) = 'VERID' then
  begin
    Config.VersionID := VersionID;
    WriteLn('Updating Telegard Version ID . . . ');
    OpenFile(ConfigFile, 65, SizeOf(ConfigRec));
    Write(ConfigFile, Config);
    Close(ConfigFile);
    WriteLn('Complete.');
    Halt(0);
  end;
  if Config.VersionID <> VersionID then
  begin
    WriteLn('++ CONFIG.TG version id does not match current Telegard version level --');
    WriteLn('if recently upgrading, please run UPDATE.EXE to update your data files.');
    WriteLn;
    WriteLn('       Reported level  ', Hi(Config.VersionID), '.',
      zeropad(Lo(Config.VersionID), 2));
    WriteLn('         System level  ', VersionMajor, '.', zeropad(VersionMinor, 2));
    WriteLn;
    WriteLn('If you have not recently upgraded your system, it is possible that your');
    WriteLn('configuration file has been damaged -- if you are absolutely positive');
    WriteLn('you do not need to run the UPDATE utility, run TELEGARD VERID');
    Halt(exiterrors);
  end;
  StartupText[1] := DecodeName('37!UะdOv|') + BBSVersionText + RegistrationName;
  StartupText[2] := DecodeName('41yYYYT Tห{{') + BBSVersionText + RegistrationName + #13;
  StartupText[3] := DecodeName('430iXQXZ\OYljvK#|.') + BBSVersionText + RegistrationName + #13;
  StartupText[4] := DecodeName('52z			W#WญVQx') + BBSVersionText + RegistrationName + #13 + '---' + #13;
  locknotify := Config.OpenFileTimeout;
  lockretries := Config.OpenFileAtt;
  locktimeout := Config.OpenFileAbort;
  lockdelay := Config.OpenFileDelay;
  InitP.init;

  if PackQWKAtStartup or UnpackQWKAtStartup or SortAtStartup then
  begin
    initvars;
    loadsysop;
    if UnpackQWKAtStartup then recieverep;
    if PackQWKAtStartup then sendqwk;
    if SortAtStartup then
    begin
      ScanAreaLoad := True;
      qwkscan := True;
      FileEditAction := dovalidate;
      doallfiles(True, False, '');
    end;
    lcolor(7);
    Halt(StartupSuccessLevel);
  end;

  repeat
    LocalSysOpOverride := not Config.LocalSec;
    wantout := True;
    CheckSnow := Config.CGASnow;
    DirectVideo := not Config.UseBIOS;
    wfcmenus;
    OpenSysOpLog;
    if not ExitRequested then
    repeat
      initsession;
      HangUp := False;
      next := False;
      logoffnow := False;
      hxlogoff := False;
      HangUpOnExit := False;
      inuseredit := False;
      CurrentUserNum := -1;
      purgedir(ConfigDir + '\', '*.*');
      purgedir(ConfigDir + '\MAIL\', '*.*');
      purgedir(ConfigDir + '\FILE\', '*.*');
      purgedir(ConfigDir + '\ARC\', '*.*');
      DailyMaintenance;
      initactivity;
      logon;
      MenuDepth := 0;
      for Index := 1 to 8 do MenuStack[Index] := '';
      PreviousMenuPath := Config.LogonMenu + '.MNU';
      if not exist(MenuFilePath(PreviousMenuPath)) then
      begin
        syslog('"' + Config.MenuPath + PreviousMenuPath + '" is MISSING.  Loaded "MAIN.MNU" instead.');
        PreviousMenuPath := 'MAIN.MNU';
      end;
      MenuOverridePath := MenuFilePath(PreviousMenuPath);
      LoadMenu(True);

      if Novice in ThisUser.Flags then chelplevel := 2 else chelplevel := 1;
      NextCommand := '';
      Index := 1;
      while (Index <= noc) and (NextCommand = '') do
      begin
        if cmdr^[Index].Keys = 'FIRSTCMD' then
          if aacs(cmdr^[Index].ACS) then NextCommand := 'FIRSTCMD';
        Inc(Index);
      end;
      ExecuteFirst := NextCommand = 'FIRSTCMD';
      while not HangUp do
      begin
        if ExecuteFirst then
        begin
          ExecuteFirst := False;
          Command := NextCommand;
          NextCommand := '';
        end
        else PromptMenuCommand(Command);
        if (Copy(Command, 1, 2) = '\\') and aacs(Config.SOp) then
        begin
          domenucommand(Handled, Copy(Command, 3, Length(Command) - 2), NextCommand);
          if NextCommand <> '' then Command := NextCommand
          else Command := '';
        end;
        if Command <> '' then
        begin
          NextCommand := '';
          repeat
            ExecuteMenuCommand(Command, NextCommand);
          until NextCommand = '';
        end;
      end;

      if ExitAfterCall then
      begin
        BBSExitLevel := StartupSuccessLevel;
        HangUp := True;
        ExitRequested := True;
        HangUpOnExit := True;
      end;
      logoff;
      sl1('`0BLogoff `0E[' + FormatTimeStamp(ErrorDateFormat, ltime) + ']`07');
      updateactivity;
      OpenSysOpLog;
      purgedir(ConfigDir + '\', '*.*');
      purgedir(ConfigDir + '\MAIL\', '*.*');
      purgedir(ConfigDir + '\FILE\', '*.*');
      purgedir(ConfigDir + '\ARC\', '*.*');
      if Com_Carrier and (not logoffnow) and (not hxlogoff) then
      begin
        term_ready(False);
        if resetmodem then ;
      end;
      if logoffnow then ExitRequested := False;
    until not logoffnow;
    if ExitAfterCall then
    begin
      BBSExitLevel := StartupSuccessLevel;
      HangUp := True;
      ExitRequested := True;
      HangUpOnExit := True;
    end;
  until ExitRequested;

  OpenSysOpLog;
  if HangUpOnExit then
    if not hxlogoff then
      if resetmodem then ;
  term_ready(True);
  remove_port;
  update_nodeid(NodeNumber, 1);
  if (Config.ScreenSize <> 0) or (scrlines > -1) then TextMode(StartupVideoMode);
  lcolor(14);
  ClrScr;
  WriteLn('Exiting with ERRORLEVEL ', BBSExitLevel,
    ' at ' + FormatTimeStamp(ErrorDateFormat, ltime));
  lcolor(7);
  Halt(BBSExitLevel);
end.
