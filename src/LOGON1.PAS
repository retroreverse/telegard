unit LOGON1;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure logoff;
procedure findchoptime;
procedure getuser;
procedure logon;

implementation

uses Crt, Fossil, MiscX, SysOp11, Logon2, Common3, Language, FileQue, CUser, MailRead, Mail3, Email,
  SysOp21, SysOp3, Groups, NewUsers, Misc1, Script;

{$I+}
procedure logoff;
var
  LogonStamp, SecondsOnline: LongInt;
  CallerIndex, MinutesOnline, Reserved: Integer; { preserve the original frame }
  Caller: LCallers;
begin
  if (CurrentUserNum > -1) and useron then
  begin
    slogging := True;
    if trapping then
    begin
      if next then
      begin
        WriteLn(trapfile);
        WriteLn(trapfile, 'NO CARRIER');
      end;
      Close(trapfile);
      trapping := False;
    end;
    LogonStamp := ltime;
    OpenFile(LastOnFile, $12, SizeOf(LCallers));
    for CallerIndex := Integer(FileSize(LastOnFile) - 1) downto 0 do
    begin
      Seek(LastOnFile, CallerIndex);
      Read(LastOnFile, Caller);
      if Caller.Caller = SessionCallerNumber then
      begin
        Caller.DK := SessionDownloadKB;
        Caller.UK := SessionUploadKB;
        Caller.Downloads := SessionDownloads;
        Caller.Uploads := SessionUploads;
        Caller.LogoffTime := ltime;
        LogonStamp := Caller.LogonTime;
        Seek(LastOnFile, CallerIndex);
        Write(LastOnFile, Caller);
        Break;
      end;
      if Caller.Caller < SessionCallerNumber then Break;
    end;
    Close(LastOnFile);
    SecondsOnline := ltime - timeon;
    MinutesOnline := (SecondsOnline + 30) div 60;
    if choptime > 0 then
      Inc(ThisUser.TLToday, choptime div 60);
    ThisUser.TLToday := nsl div 60;
    ThisUser.LastMsg := board;
    ThisUser.LastFile := CurrentFileAreaNum;
    if FormatTimeStamp('%m/%d/%y', LogonStamp) <> Date then
    begin
      ThisUser.TodayCalls := 0;
      ThisUser.TLToday := Config.TimeAllow[ThisUser.SL];
      ThisUser.TBToday := 0;
      ThisUser.TodayDK := 0;
      ThisUser.TodayDL := 0;
    end;
    ThisUser.LastDate := ltime;
    Inc(ThisUser.TotalCalls);
    ThisUser.Illegal := 0;
    ThisUser.TotalTime := MinutesOnline + ThisUser.TotalTime;
    if checknodemsg(NodeNumber) then ;
    OpenFile(UserFile, $41, SizeOf(UserRec));
    if (FileSize(UserFile) - 1 >= CurrentUserNum) and (CurrentUserNum > -1) then
    begin
      Seek(UserFile, CurrentUserNum);
      Write(UserFile, ThisUser);
    end;
    Close(UserFile);
    if (spd <> 'KB') or Config.UpdateLocal then
      inchistory($11, MinutesOnline);
    SetWindow(1, 1, 80, ScreenRows);
    ClrScr;
    if next then
      sl1('`0C>>*>*>*> Carrier Lost <*<*<*<<`07');
    sl1('`09Time online: `0B' + cstrl(MinutesOnline) + '`07');
  end;
  CurrentUserNum := -1;
end;
{$I-}

procedure findchoptime;
var
  EventIndex: Integer;
  SecondsUntilEvent: LongInt;
begin
  choptime := 0;
  EventIndex := nextevent(True);
  if EventIndex <> -1 then
  begin
    SecondsUntilEvent := eventtime(EventIndex) - ltime;
    if nsl > SecondsUntilEvent then
      choptime := nsl - SecondsUntilEvent;
  end;
end;

{$I+}
procedure getuser;
var
  Account: UserRec;
  UserName: String;
  Rip, Ansi, Avatar, Finished: Boolean;
  WelcomeNumber: Integer;
  Tries, EmptyTries, PasswordTries: Byte;
  Reply: String[60];
  Area: LongInt;

  function CheckPassword(LoginName: String; var Attempts: Byte; Reply: String): Boolean;
  var
    Allowed: Boolean;
    Password, DataPhone, VoicePhone: String[25];
    Delimiter: Integer;

    procedure DisplayCheck(S: String);
    begin
      useron := True;
      if not Config.DisplaySec then
        WriteConsoleText(S);
      useron := False;
    end;

    procedure CompletePhone(var Answer: String; Phone, Kind: String; PhoneType: Byte);
    var
      Mask: String[25];
      Index: Integer;
    begin
      Mask := '';
      for Index := 1 to Length(Phone) - 4 do
        if isdigit(Phone[Index]) then
          Mask := Mask + '#'
        else
          Mask := Mask + Phone[Index];
      if Answer = '' then
      begin
        clearparams;
        setparam(1, Mask);
        DisplayCheck(' ' + caps(Kind) + ' phone # - ' + Phone);
        inputmain(aonoff(PhoneType = 1, LangStr($162), LangStr($163)),
          Answer, [' '..#254] - [';'], Ord(LangChar($157, 1)), 4, 1, 4);
      end
      else
        while Length(Answer) > 4 do Delete(Answer, 1, 1);
      Answer := Copy(Phone, 1, Length(Phone) - 4) + Answer;
    end;

  begin
    Allowed := True;
    CheckPassword := True;
    if tshuttlelogon <= 0 then
    begin
      Password := '';
      DataPhone := '';
      VoicePhone := '';
      Delimiter := Pos(';', Reply);
      if Delimiter > 0 then
      begin
        Password := Copy(Password, 1, Delimiter - 1);
        Delete(Reply, 1, Delimiter);
        Delimiter := Pos(';', Reply);
        if Delimiter > 0 then
        begin
          DataPhone := Copy(Reply, 1, Delimiter - 1);
          Delete(Reply, 1, Delimiter);
          VoicePhone := Reply;
        end
        else
          DataPhone := Reply;
      end
      else
        Password := Reply;
      if Password = '' then
      begin
        if (not Config.HiddenPW) and (crc32str(Account.PWText) = Account.PWCRC) then
          DisplayCheck(' Password - "' + Account.PWText + '"');
        inputmain(LangStr($164), Password, [' '..#254] - [';'], Ord(LangChar($157, 1)), 20, 1, 4);
      end;
      if Config.DataPW and (Length(Account.DataPh) > 4) then
        CompletePhone(DataPhone, Account.DataPh, 'data', 0)
      else
        DataPhone := Account.DataPh;
      if Config.VoicePW and (Length(Account.VoicePh) > 4) then
        CompletePhone(VoicePhone, Account.VoicePh, 'voice', 1)
      else
        VoicePhone := Account.VoicePh;
      if (crc32str(Password) <> Account.PWCRC) or
        (Account.DataPh <> DataPhone) or (Account.VoicePh <> VoicePhone) then
      begin
        lprintn($158);
        lprintn($165);
        if not next then
        begin
          UserName := '`0C>> Illegal logon "' + LoginName + '" : Tried PW="' + Password + '"';
          if Config.DataPW then UserName := UserName + ', Data#="' + DataPhone + '"';
          if Config.VoicePW then UserName := UserName + ', Voice#="' + VoicePhone + '"';
          sl1(UserName + '`07');
        end;
        Inc(Account.Illegal);
        OpenFile(UserFile, $41, SizeOf(UserRec));
        Seek(UserFile, CurrentUserNum);
        Write(UserFile, Account);
        Close(UserFile);
        Inc(Attempts);
        if Attempts >= Config.MaxLogonTries then HangUp := True;
        Allowed := False;
      end
      else if aacs1(Account, Config.SPW, 0) then
      begin
        DataPhone := '';
        inputmain(LangStr($166), DataPhone, [' '..#254], Ord(LangChar($157, 1)), 20, 1, 4);
        if DataPhone <> Config.SysOpPW then
        begin
          lprintn($158);
          lprintn($165);
          if not next then
            sl1('`0C>> Illegal login "' + LoginName + '" : Tried System PW="' + DataPhone + '"`07');
          Inc(Account.Illegal);
          OpenFile(UserFile, $41, SizeOf(UserRec));
          Seek(UserFile, CurrentUserNum);
          Write(UserFile, Account);
          Close(UserFile);
          Inc(Attempts);
          Allowed := False;
        end;
      end;
      if Attempts >= Config.MaxLogonTries then HangUp := True;
      if HangUp then
        CheckPassword := False
      else
      begin
        if (not Config.HiddenPW) and Allowed and (Account.PWText = '') then Account.PWText := Password;
        CheckPassword := Allowed;
      end;
      lprintn($158);
    end;
  end;

begin
  FillChar(ThisUser, SizeOf(ThisUser), 0);
  ThisUser.TLToday := Config.MaxLogonMins;
  ThisUser.LineLen := Config.LineLen;
  ThisUser.PageLen := 255;
  ThisUser.Flags := [Novice];
  wasnewuser := False;
  SessionCallerNumber := -1;
  topwin := 1;
  timecheck := True;
  extratime := 0;
  FreeTime := 0;
  choptime := 0;
  DownloadCount := 0;
  UploadCount := 0;
  inbank := False;
  timeon := ltime;
  TemporarySysOp := False;
  macok := False;
  board := -1;
  CurrentFileAreaNum := -1;
  InitLanguage(Config.Language, True);
  update_node(NodeNumber, LangStr($76F), LangStr($76F), '', LangStr($770), 0, -1, -1);
  sl1('');
  sl1('`0BLogin `0E[' + FormatTimeStamp('%m/%d/%Y %h:%n:%s', ltime) + ']`09' + ' (' +
    aonoff(spd = 'KB', 'Local', spd + ' bps') + ') ' +
    aonoff(Config.MultiNode, '(Node ' + cstrl(NodeNumber) + ')', '') + '`07');
  nl;
  nl;
  sprint(centre(verline(1), 79));
  sprint(centre(verline(2), 79));
  if (tshuttlelogon = 0) and Config.LanguageFirst then
  begin
    Finished := False;
    repeat
      SelectLanguage(Finished, ThisUser, True);
    until Finished or HangUp;
  end
  else
    nl;
  ThisUser.UGraphics := 0;
  ThisUser.Fallback := 0;
  if tshuttlelogon = 0 then
  begin
    case Config.AnsiType of
      1:
        begin
          detectemu(Rip, Avatar, Ansi);
          if Rip then ThisUser.UGraphics := 3
          else if Avatar then ThisUser.UGraphics := 2
          else if Ansi then ThisUser.UGraphics := 1;
          if Ansi then ThisUser.Fallback := 1;
        end;
      2: ThisUser.UGraphics := 0;
      3: ThisUser.UGraphics := 1;
    else
      if pynq(LangStr($154), False) then ThisUser.UGraphics := 1;
    end;
    printf('WELCOME');
    WelcomeNumber := 0;
    repeat
      Inc(WelcomeNumber);
      printf('WELCOME' + cstrl(WelcomeNumber));
    until (WelcomeNumber = 9) or PrintfOk or HangUp;
    nl;
  end;
  Account := ThisUser;
  Tries := 0;
  EmptyTries := 0;
  PasswordTries := 0;
  UserName := '';
  repeat
    Finished := False;
    repeat
      setparam(9, cstrl(Tries));
      if (Tries >= Config.MaxLogonTries) or (EmptyTries >= 10) then HangUp := True;
      Reply := '';
      if tshuttlelogon = 2 then
        CurrentUserNum := 0
      else
      begin
        lprintn($155);
        DoIEMSI(UserName, Reply, CurrentUserNum, (Tries = 0) and Config.IEMSI and (iemsiok = 0));
        nl;
      end;
      if (not HangUp) and (CurrentUserNum = -1) then
      begin
        clearparams;
        setparam(1, UserName);
        if allcaps(UserName) <> '' then lprintn($159);
        if pynq(LangStr($167), False) then CurrentUserNum := -1
        else CurrentUserNum := -3;
        nl;
      end;
      if UserName <> '' then Inc(Tries)
      else Inc(EmptyTries);
    until (CurrentUserNum > -3) or HangUp;
    if not HangUp then
      if CurrentUserNum = -1 then
      begin
        if not Config.OpenSystem then
        begin
          lprintn($168);
          HangUp := True;
        end
        else
          wasnewuser := True;
        Finished := True;
      end
      else
      begin
        OpenFile(UserFile, $40, SizeOf(UserRec));
        Seek(UserFile, CurrentUserNum);
        Read(UserFile, Account);
        Close(UserFile);
        if CheckPassword(UserName, PasswordTries, Reply) then Finished := True
        else
        begin
          if (Config.WatchArea <> '') and exist(Config.TextPath + 'WATCHPW.TXT') then
          begin
            Area := FindAreaIdx(Config.WatchArea, True, False);
            if Area < 0 then
            begin
              Area := 0;
              sl1('Defined password watch area does not exist.');
            end;
            postfile(Area, 'WATCHPW.TXT', 'Failed login warning', '', Account.Name, '');
            Finished := False;
          end;
          if Config.InquiryArea <> '' then
          begin
            printf('INQUIRE');
            if pynq(LangStr($169), False) then
            begin
              OpenFile(UserFile, $40, SizeOf(UserRec));
              Seek(UserFile, CurrentUserNum);
              Read(UserFile, ThisUser);
              Close(UserFile);
              Area := FindAreaIdx(Config.InquiryArea, True, False);
              if Area < 0 then
              begin
                Area := 0;
                sl1('Defined password inquiry area does not exist.');
              end;
              printf('INQUIRY');
              if not okpost(True) then
                HangUp := email1(Area, Config.SysOpName, 'Failed Login Inquiry', True)
              else
                HangUp := True;
            end;
            nl;
          end;
          useron := True;
          sclearwindow;
          useron := False;
        end;
      end;
  until Finished or HangUp;
  if not wasnewuser then ThisUser := Account;
end;
{$I-}

{$I+}
procedure logon;
var
  EventIndex, BaudIndex: Integer;
  Caller: LCallers;
  Flag: Char;
  Today, Birthday: LongInt;
  Anniversary: String[8];
  Restriction: UFlag;
begin
  getuser;
  if ThisUser.language = '' then ThisUser.language := Config.Language;
  if ThisUser.language = '' then ThisUser.language := CurLanguage.FileName;
  if Config.LanguageFirst then
  begin
    if CurLanguage.FileName <> ThisUser.language then
      if pynq(LangStr($15A), True) then InitLanguage(ThisUser.language, False);
  end
  else
    InitLanguage(ThisUser.language, False);
  timecheck := False;
  if (LockedOut in ThisUser.Status) and not HangUp then
  begin
    printf(ThisUser.LockFile);
    syslog('`0C[*] `0B' + ThisUser.Name +
      '`0C --> `0EAttempt to access system when locked out `0C <--`07');
    pausemsg('');
    HangUp := True;
  end;
  EventIndex := checkevents('A');
  if (EventIndex <> -1) and not HangUp then
    if not aacs(Common.EventList^[EventIndex].ExecData) then
    begin
      nl;
      printf('NOACS' + cstrl(EventIndex));
      if PrintfOk then lprintn($16A);
      syslog('`0C[*] `0B' + ThisUser.Name +
        '`0C --> `0EAttempt to access system during ACS event`0C <--`07');
      pausemsg('');
      HangUp := True;
    end;
  if Config.MultiNode then
  begin
    if not aacs(NodeData.LogonACS) then
    begin
      nl;
      printf('NODEA' + cstrl(NodeNumber));
      if PrintfOk then lprintn($16E);
      syslog('`0C[*] `0B' + ThisUser.Name +
        '`0C ---> `0ENot enough ACS security to login on node `0C<---`07');
      pausemsg('');
      HangUp := True;
    end;
    if Config.CheckMulti then
      if onnode(ThisUser.UserID) > -1 then
      begin
        lprintn($153);
        syslog('`0C[*] `0B' + ThisUser.Name +
          '`0C ---> User already logged onto another node `0C<---`07');
        pausemsg('');
        HangUp := True;
      end;
  end;
  if wasnewuser then newuser;
  if not HangUp then
    if (not (NewUserMsg in ThisUser.Flags)) and (Config.NewApp <> '') then
    begin
      nl;
      printf('NEWAPP');
      if email1(0, Config.NewApp, 'New User Application', True) then
        ThisUser.Flags := ThisUser.Flags + [NewUserMsg];
    end
    else
      ThisUser.Flags := ThisUser.Flags + [NewUserMsg];
  if FormatTimeStamp('%m/%d/%y', ThisUser.LastDate) <> Date then
  begin
    ThisUser.TodayCalls := 0;
    ThisUser.TLToday := Config.TimeAllow[ThisUser.SL];
    ThisUser.TBToday := 0;
    ThisUser.TodayDK := 0;
    ThisUser.TodayDL := 0;
  end;
  if (ThisUser.UGraphics <> 0) and (spd <> 'KB') then
    if value(spd) < Config.GraphicsBaud then
    begin
      lpromptn($175);
      ThisUser.UGraphics := 0;
      ThisUser.Fallback := 0;
    end;
  if FTimePerCall in ThisUser.AC then ThisUser.TLToday := Config.TimeAllow[ThisUser.SL];
  if not HangUp then
  begin
    useron := True;
    schangewindow(not cwindowon, SystemSettings.curwindow);
    if ReadSystemSettings then
    begin
      if (spd <> 'KB') or Config.UpdateLocal then
      begin
        Inc(SystemSettings.callernum);
        SessionCallerNumber := SystemSettings.callernum;
      end;
      WriteSystemSettings;
    end
    else
      sl1('Error: Unable to update caller number.');
    WriteConsoleText(' - Successful Login -');
    sl1('`0B' + cstrl(SystemSettings.callernum) + '`09 -- `0B' + ThisUser.Name +
      '`09 -- `0B' + 'Today ' + cstrl(Integer(ThisUser.TodayCalls) + 1) + '`07');
    update_node(NodeNumber, ThisUser.RealName, ThisUser.Name, ThisUser.Location,
      LangStr($76D), ltime, -1, ThisUser.UserID);
    useron := False;
    inittrapfile;
    lprintn($161);
    timeon := ltime;
    extratime := 0;
    FreeTime := 0;
    Com_Flush_Rx;
    useron := True;
    readboard := -1;
    readuboard := -1;
    SessionDownloadKB := 0;
    SessionUploadKB := 0;
    SessionDownloads := 0;
    SessionUploads := 0;
  end;
  if (EventIndex <> -1) and aacs(Common.EventList^[EventIndex].ExecData) then
    printf('ACS' + cstrl(EventIndex));
  if (not HangUp) and (((RLogon in ThisUser.AC) and (ThisUser.TodayCalls >= 1)) or
    (Config.CallAllow[ThisUser.SL] <= ThisUser.TodayCalls)) then
  begin
    if RLogon in ThisUser.AC then lprintn($15F)
    else lprintn($160);
    sl1('`0C*!* Call limit exceeded, logged user off.`07');
    pausemsg('');
    HangUp := True;
  end;
  if (not HangUp) and (ThisUser.TLToday <= 0) and (ThisUser.TimeBank <= 0) then
  begin
    lprintn($15E);
    sl1('`0C*!* Time limit exceeded, logged user off.`07');
    pausemsg('');
    HangUp := True;
  end;
  if ThisUser.ExpireDate <> '' then
    if str2unix(ThisUser.ExpireDate) <= ltime then
    begin
      printf('EXPIRED' + ThisUser.Level);
      if PrintfOk then printf('EXPIRED');
      if PrintfOk then lprintn($15D);
      sl1('User account expired.');
      if ThisUser.ExpireTo = '!' then
      begin
        ThisUser.Status := ThisUser.Status + [UDeleted];
        ThisUser.Level := '!';
        sl1('*!* User account toggled for deletion.');
      end
      else
      begin
        ReadValidationLevel(ThisUser.ExpireTo);
        if ThisUser.SL < CurrentLevel.SL then
          sl1('>> User account upgraded to ' + CurrentLevel.Desc)
        else
          sl1('>> User account downgraded to ' + CurrentLevel.Desc);
        autoval(ThisUser, CurrentUserNum, CurrentLevel.SL >= ThisUser.SL, ThisUser.ExpireTo);
      end;
      printf('EXPIRE-' + ThisUser.Level);
      if PrintfOk then
        if ThisUser.Level = '!' then lprintn($15C)
        else lprintn($16B);
    end
    else if str2unix(ThisUser.ExpireDate) - ltime < 30 * 86400 then
    begin
      printf('EXPIRY' + ThisUser.Level);
      if PrintfOk then printf('EXPIRY');
      if PrintfOk then lprintn($15B);
    end;
  if (CurrentUserNum > -1) and not HangUp then
  begin
    Inc(ThisUser.TodayCalls);
    if (spd <> 'KB') or Config.UpdateLocal then
    begin
      inchistory($12, 1);
      if spd = 'KB' then
        inchistory($1E, 1)
      else
        for BaudIndex := 1 to 25 do
          if value(spd) = SysopValues[BaudIndex] then inchistory(BaudIndex + 30, 1);
    end;
    if (spd <> 'KB') or Config.UpdateLocal then
    begin
      FillChar(Caller, SizeOf(Caller), 0);
      Caller.Caller := SessionCallerNumber;
      Caller.Handle := ThisUser.Name;
      Caller.RealName := ThisUser.RealName;
      if spd = 'KB' then Caller.LogonSpeed := 0
      else Caller.LogonSpeed := value(spd);
      Caller.LogonTime := ltime;
      Caller.Location := ThisUser.Location;
      if wasnewuser then Caller.NewUser := True;
      if HiddenLog in ThisUser.Flags then Caller.Hidden := True;
      Caller.Node := NodeNumber;
      OpenFile(LastOnFile, $11, SizeOf(LCallers));
      Seek(LastOnFile, FileSize(LastOnFile));
      Write(LastOnFile, Caller);
      Close(LastOnFile);
    end;
  end;
  if not HangUp then
  begin
    if trapping then sl1('Trapping all activity');
    if (not (FNoPWChange in ThisUser.AC)) and (Config.PassDays > 0) and
      (ltime - str2unix(ThisUser.PWDate) > LongInt(Config.PassDays) * 86400) then
    begin
      sl1('>> Password expired, forced user to update password.');
      cstuff($52, 1, False, ThisUser, CurrentUserNum);
    end;
  end;
  macok := True;
  if not HangUp then readinmacros;
  if not HangUp then
  begin
    if not (ThisUser.LastConf in ['@'..'Z']) then ThisUser.LastConf := '@';
    if not aacs(Common.Groups[ThisUser.LastConf].ACS) then ThisUser.LastConf := '@';
    curconf := ThisUser.LastConf;
    loadboard(ThisUser.LastMsg);
    loadfileboard(ThisUser.LastFile);
    if not mbaseac(ThisUser.LastMsg) then
    begin
      ThisUser.LastMsg := 0;
      loadboard(ThisUser.LastMsg);
      while (ThisUser.LastMsg < numboards) and (not mbaseac(ThisUser.LastMsg)) do
      begin
        Inc(ThisUser.LastMsg);
        loadboard(ThisUser.LastMsg);
      end;
      if not mbaseac(ThisUser.LastMsg) then ThisUser.LastMsg := 1;
    end;
    if not fbaseac(ThisUser.LastFile) then
    begin
      ThisUser.LastFile := 0;
      loadfileboard(ThisUser.LastFile);
      while (not fbaseac(ThisUser.LastFile)) and (ThisUser.LastFile < maxulb) do
      begin
        Inc(ThisUser.LastFile);
        loadfileboard(ThisUser.LastFile);
      end;
      if not fbaseac(ThisUser.LastFile) then ThisUser.LastFile := 1;
    end;
    newcomptables;
    newdate := runix(ThisUser.LastDate);
  end;
  if (not HangUp) and ((ThisUser.SL = 255) and (tshuttlelogon = 0)) then
  begin
    if pynq(LangStr($16C), False) then tshuttlelogon := 1;
    nl;
  end;
  if tshuttlelogon = 0 then
  begin
    if (not HangUp) and (Config.LCallInLogon > 0) then
      lastcallers(aonoff(Config.LCallInLogon = 1, '', 'R;') + '5;10');
    if not HangUp then
    begin
      printf('LOGON');
      PrintfOk := False;
      EventIndex := 0;
      repeat
        Inc(EventIndex);
        printf('LOGON' + cstrl(EventIndex));
      until (EventIndex = 9) or PrintfOk or HangUp;
    end;
    if not HangUp then printf('SL' + cstrl(ThisUser.SL));
    if not HangUp then printf('LEVEL' + ThisUser.Level);
    if not HangUp then
      for Flag := 'A' to 'Z' do
        if Flag in ThisUser.AFlags1 then printf('FLAGS1' + Flag);
    if not HangUp then
      for Flag := 'A' to 'Z' do
        if Flag in ThisUser.AFlags2 then printf('FLAGS2' + Flag);
    if not HangUp then
      for Restriction := RLogon to FNoDLTime do
        if Restriction in ThisUser.AC then
          printf('RESTRIC' + Copy('LCVA&ENPKMG12345678', Ord(Restriction) + 1, 1));
    Today := rtime;
    Anniversary := Copy(ThisUser.BirthDate, 1, 6);
    if str2unix(Anniversary + FormatTimeStamp('%y', ltime)) > Today then
      Anniversary := Anniversary + cstrl(value(FormatTimeStamp('%y', ltime)) - 1)
    else
      Anniversary := Anniversary + FormatTimeStamp('%y', ltime);
    Birthday := str2unix(Anniversary);
    if (not HangUp) and (Birthday <= Today) and (runix(ThisUser.LastDate) < Birthday) then
    begin
      if Birthday <> Today then printf('BDAYS')
      else printf('BDAY');
      if not PrintfOk then nl;
    end;
  end;
  if not HangUp then
  begin
    runscript('LOGON ' + aonoff(tshuttlelogon > 0, '1', '0'), False);
    topscr;
    findchoptime;
    Today := nsl;
    while Today mod 60 <> 0 do Inc(Today);
    if choptime > 0 then
    begin
      EventIndex := nextevent(True);
      printf('EVENT' + cstrl(EventIndex));
      if PrintfOk then printf('EVENT');
      if PrintfOk then
      begin
        lprintn($16F);
        lprintn($170);
      end;
    end;
  end;
  if (Alert in ThisUser.Status) and sysop then ChatRequested := True;
  tshuttlelogon := 0;
end;
{$I-}

end.
