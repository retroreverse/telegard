unit SYSOP11;

{ External interfaces verified at the NEWUSERS call sites. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure chuser;

procedure dailystats;
procedure weeklystats(Node: astr);
procedure hourlystats(Node: astr);
procedure showlogs;
procedure inchistory(Item: Byte; Count: LongInt);
procedure versioninfo;
procedure initactivity;
procedure updateactivity;
procedure zlog;

var
  NodeActivityUpdated: LongInt;  { Node activity updated in SYSOP11 }

implementation

uses
  ARCVIEW, Common3, DosFile, MiscX, Fossil, TimeJunk, Logon2, Groups,
  Misc1;



{$I+}
{ Initialize activity and update Activity.Started. }
procedure initactivity;
var
  Activity: NodeActivityRecord;  { Data written to NodeActivityFile }
  Index: LongInt;  { Record position for NodeActivityFile }
begin
  OpenFile(NodeActivityFile, 66, SizeOf(Activity));
  if Config.MultiNode then Index := NodeNumber - 1
  else Index := 0;
  FillChar(Activity, SizeOf(Activity), 0);
  Seek(NodeActivityFile, FileSize(NodeActivityFile));
  while FileSize(NodeActivityFile) <= Index do Write(NodeActivityFile, Activity);
  Seek(NodeActivityFile, Index);
  Read(NodeActivityFile, Activity);
  if Activity.Started = 0 then Activity.Started := COMMON.ltime;
  NodeActivityUpdated := COMMON.ltime;
  Seek(NodeActivityFile, Index);
  Write(NodeActivityFile, Activity);
  Close(NodeActivityFile);
end;

{ Update activity and update Stamp.Sec. }
procedure updateactivity;
var
  Activity: NodeActivityRecord;  { Data read from NodeActivityFile }
  Stamp: DateTimeRec;  { Working DateTimeRec record }
  Today: LongInt;  { Today from COMMON.dt2unix }
  Minutes, Slot: Integer;  { Minutes and slot for updateactivity }
begin
  OpenFile(NodeActivityFile, 66, SizeOf(Activity));
  if Config.MultiNode then Seek(NodeActivityFile, NodeNumber - 1)
  else Seek(NodeActivityFile, 0);
  Read(NodeActivityFile, Activity);
  COMMON.unix2dt(NodeActivityUpdated, Stamp);
  Stamp.Sec := 0;
  NodeActivityUpdated := COMMON.dt2unix(Stamp);
  Today := COMMON.ltime;
  COMMON.unix2dt(Today, Stamp);
  Stamp.Sec := 0;
  Today := COMMON.dt2unix(Stamp);
  while NodeActivityUpdated < Today do
  begin
    COMMON.unix2dt(NodeActivityUpdated, Stamp);
    if Stamp.Min < 20 then
    begin
      Slot := 0;
      Minutes := 20 - Stamp.Min;
    end
    else if Stamp.Min < 40 then
    begin
      Slot := 1;
      Minutes := 40 - Stamp.Min;
    end
    else
    begin
      Slot := 2;
      Minutes := 60 - Stamp.Min;
    end;
    Inc(NodeActivityUpdated, 60 * Minutes);
    if NodeActivityUpdated > Today then Dec(Minutes, (NodeActivityUpdated - Today) div 60);
    Inc(Activity.HourlyMinutes[Stamp.Hour], Minutes);
    Inc(Activity.WeeklyMinutes[Stamp.Dow, Stamp.Hour * 3 + Slot], Minutes);
  end;
  if Config.MultiNode then Seek(NodeActivityFile, NodeNumber - 1)
  else Seek(NodeActivityFile, 0);
  Write(NodeActivityFile, Activity);
  Close(NodeActivityFile);
end;


{$I-}
{ Update AboutScreenShown during versioninfo. }
procedure versioninfo;
var
  Reserved: array[1..4] of Byte; { Original stack frame reserves four bytes. }
begin
  nl;
  sprint(centre('`0E' + verline(1), ThisUser.LineLen));
  sprint(centre('`0E' + verline(2), ThisUser.LineLen));
  nl;
  sprint('`07  Additional programming  `0BMartin Pollard');
  sprint('`07        Compilation date  `0B' + verline(4));
  sprint('`07   Operating environment  `0A' + OperatingEnvironment + ' Version ' + DosVersionText);
  sprint('`07  Hardware Specification  `09' + HardwareSpecification);
  sprint('`07           Fossil Driver  `01' + FossilIdent);
  nl;
  sprint('`07Squish is a trademark of Scott J. Dudley.');
  sprint('`07JAM(mbp) - Copyright 1993 Joaquim Homrighausen, Andrew Milner, Mats Birch,');
  sprint('             Mats Wallin.  All Rights Reserved.');
  nl;
  AboutScreenShown := True;
end;


{$I+}
{ Update UserName and Number during chuser. }
procedure chuser;
var
  UserName: astr;  { User name for chuser }
  Number: LongInt;  { Record position for UserFile }
begin
  UserName := '';
  input(LangStr(1778), UserName, 36, 3, 0);
  Number := finduser(UserName);
  if Number >= 0 then
  begin
    OpenFile(UserFile, 66, SizeOf(UserRec));
    Seek(UserFile, CurrentUserNum);
    Write(UserFile, ThisUser);
    Seek(UserFile, Number);
    Read(UserFile, ThisUser);
    Close(UserFile);
    CurrentUserNum := Number;
    choptime := 0;
    extratime := 0;
    FreeTime := 0;
    syslog('`0C#*#*#*# Changed to ' + ThisUser.Name + '`07');
    topscr;
    newcomptables;
    readinmacros;
    update_node(NodeNumber, ThisUser.RealName, ThisUser.Name, ThisUser.Location,
      LangStr(1901), -1, -1, ThisUser.userID);
  end;
end;


{$I-}
{$I+}
{ Update Graphics and Maximum during dailystats. }
procedure dailystats;
var
  Month: ShortInt;  { Month from value }
  Graphics, Top: Boolean;  { Graphics and top flag for dailystats }
  Maximum, I, Level: Integer;  { Maximum, i and level for dailystats }
  Daily: array[1..24] of record
    Percent: Integer;  { +0x00 Percent in SYSOP11 }
    Day, Month: ShortInt;  { Day and month in SYSOP11 }
  end;
  RecordData: HistoryRec;
begin
  lprintn(1780);
  Graphics := okansi or okavatar;
  for I := 1 to 24 do
  begin
    Daily[I].Day := -1;
    Daily[I].Month := -1;
    Daily[I].Percent := 0;
  end;
  OpenFile(HistoryFile, 64, SizeOf(RecordData));
  if FileSize(HistoryFile) < 24 then I := 25 - FileSize(HistoryFile)
  else
  begin
    Seek(HistoryFile, FileSize(HistoryFile) - 24);
    I := 1;
  end;
  while (I <= 24) and (not Eof(HistoryFile)) do
  begin
    Read(HistoryFile, RecordData);
    Daily[I].Day := value(Copy(RecordData.Date, 4, 2));
    Daily[I].Month := value(Copy(RecordData.Date, 1, 2));
    Daily[I].Percent := Round(RecordData.Active / 1440 * 100);
    if Daily[I].Percent > 100 then Daily[I].Percent := 100;
    Inc(I);
  end;
  Close(HistoryFile);
  Maximum := Daily[1].Percent;
  for I := 2 to 24 do
    if Daily[I].Percent > Maximum then Maximum := Daily[I].Percent;
  Level := 0;
  repeat
    Inc(Level, 5);
  until Level >= Maximum;
  if Level < 100 then Level := Level + 5;
  Top := True;
  while Level > 0 do
  begin
    sprompt('`0F' + mnr(Level, 3) + ' `09');
    if Top then sprompt(aonoff(Graphics, #194, '+'))
    else sprompt(aonoff(Graphics, #181, '+') + '`0C');
    for I := 1 to 24 do
      if Daily[I].Percent > Level - 5 then
        sprompt(aonoff(Top, '`0C', '') +
          aonoff(Graphics, ' '#219#219, ' ##') + aonoff(Top, '`09', ''))
      else if not Top then sprompt('   ')
      else if (I > 0) and (Daily[I - 1].Percent > Level - 5) then
        sprompt(aonoff(Graphics, ' '#196#196, ' --'))
      else sprompt(aonoff(Graphics, #196#196#196, '---'));
    if Top then sprint(aonoff(Graphics, #196#191, '-.'))
    else sprint('`09' + aonoff(Graphics, ' '#179, ' |'));
    Dec(Level, 5);
    Top := False;
  end;
  sprompt('`0F  0 `09' + aonoff(Graphics, #193, '+'));
  for I := 1 to 24 do sprompt(aonoff(Graphics, #196#205#205, '-=='));
  sprint(aonoff(Graphics, #196#217, '-'''));
  sprompt('`0A  %   ');
  for I := 1 to 24 do
    if Daily[I].Day > 0 then sprompt(zeropad(Daily[I].Day, 2) + ' ')
    else sprompt('   ');
  nl;
  sprompt('`0B      ');
  Month := 0;
  for I := 1 to 24 do
    if (Daily[I].Month <> -1) and (Daily[I].Month <> Month) then
    begin
      sprompt(Copy(LangStr(Daily[I].Month + 65), 1, 3));
      Month := Daily[I].Month;
    end
    else sprompt('   ');
  nl;
  nl;
end;
{$I-}

{$I+}
{ Update Graphics and Slot during weeklystats. }
procedure weeklystats(Node: astr);
var
  Percent, Days, Day, Slot: LongInt;  { Percent, days, day and slot for weeklystats }
  Graphics: Boolean;  { Graphics flag for weeklystats }
  Stamp: DateTimeRec;  { Working DateTimeRec record }
  DayCount, DayMinutes: array[0..6] of LongInt;  { Day count and day minutes table for weeklystats }
  Activity: NodeActivityRecord;  { Data read from NodeActivityFile }

  { Display a prompt for weeklystats. }
  procedure Plot(Value: LongInt);
  begin
    case Integer(Value) of
      0: sprompt(' ');
      1..24: sprompt(aonoff(Graphics, #176, '.'));
      25..49: sprompt(aonoff(Graphics, #177, 'x'));
      50..74: sprompt(aonoff(Graphics, #178, 'X'));
      75..200: sprompt(aonoff(Graphics, #219, '#'));
      else sprompt('?');
    end;
  end;

  { Update Stamp.Dow for weeklystats. }
  procedure PreviousDay;
  begin
    if Stamp.Dow > 0 then Stamp.Dow := Stamp.Dow - 1
    else Stamp.Dow := 6;
  end;

begin
  Graphics := okansi or okavatar;
  if Node = '' then Slot := NodeNumber - 1
  else Slot := value(Node) - 1;
  if (Slot < 0) or (not Config.MultiNode) then Slot := 0;
  OpenFile(NodeActivityFile, 64, SizeOf(Activity));
  Seek(NodeActivityFile, Slot);
  Read(NodeActivityFile, Activity);
  Close(NodeActivityFile);
  clearparams;
  setparam(1, unix2ufmt(Activity.Started));
  setparam(2, cstrl(Slot + 1));
  lprintn(1781);
  sprint('`09     ' + aonoff(Graphics, #218, '.') +
    replicate(aonoff(Graphics, #196, '-'), 72) + aonoff(Graphics, #191, '.'));
  Days := (COMMON.ltime - Activity.Started) div 86400;
  if Days = 0 then Days := 1;
  COMMON.getdatetime(Stamp);
  for Day := 0 to 6 do
  begin
    DayCount[Day] := 0;
    DayMinutes[Day] := 0;
  end;
  PreviousDay;
  while Days > 0 do
  begin
    Inc(DayCount[Stamp.Dow]);
    Dec(Days);
    PreviousDay;
  end;
  for Day := 0 to 6 do
  begin
    for Slot := 0 to 71 do Inc(DayMinutes[Day], Activity.WeeklyMinutes[Day, Slot]);
    if DayCount[Day] = 0 then DayCount[Day] := 1;
  end;
  COMMON.getdatetime(Stamp);
  for Day := 0 to 6 do
  begin
    sprompt(aonoff(Stamp.Dow = Day, '`8E', '`0E') + ' ' +
      Copy(LangStr(Day + 46), 1, 3) + ' `09' + aonoff(Graphics, #181, '|') + '`0B');
    for Slot := 0 to 71 do
    begin
      Percent := 0;
      if DayCount[Day] > 0 then
        Percent := Round(Activity.WeeklyMinutes[Day, Slot] / (DayCount[Day] * 20) * 100);
      Plot(Percent);
    end;
    sprint('`09' + aonoff(Graphics, #179, '|'));
  end;
  sprint('`09     ' + aonoff(Graphics, #192, '`') +
    replicate(aonoff(Graphics, #196, '-'), 72) + aonoff(Graphics, #217, ''''));
  lprintn(1783);
  lprintn(1784);
  sprompt('`0F               ' + aonoff(Graphics, #186, '['));
  for Day := 1 to 4 do
    for Slot := 1 to 4 do Plot(Day * 25 - 1);
  sprompt(aonoff(Graphics, #186, ']') + '        ');
  for Day := 0 to 6 do
    sprompt(aonoff(Stamp.Dow = Day, '`8E', '`0E') +
      Copy(LangStr(Day + 46), 1, 3) + '  ');
  nl;
  lpromptn(1785);
  for Day := 0 to 6 do
  begin
    if DayMinutes[Day] > 1 then Percent := Round(DayMinutes[Day] / DayCount[Day] / 1440 * 100)
    else Percent := 0;
    Plot(Percent);
    sprompt(zeropad(Percent, 2) + '% ');
  end;
  nl;
  nl;
end;
{$I-}

{$I+}
{ Update Graphics and Level during hourlystats. }
procedure hourlystats(Node: astr);
var
  Maximum, I, Level, Days: LongInt;  { Maximum, i, level and days for hourlystats }
  Percent: array[0..23] of LongInt;  { Percent table for hourlystats }
  Graphics, Top: Boolean;  { Graphics and top flag for hourlystats }
  Activity: NodeActivityRecord;  { Data read from NodeActivityFile }
begin
  Graphics := okansi or okavatar;
  if Node = '' then Level := NodeNumber - 1
  else Level := value(Node) - 1;
  if (Level < 0) or (not Config.MultiNode) then Level := 0;
  OpenFile(NodeActivityFile, 64, SizeOf(Activity));
  Seek(NodeActivityFile, Level);
  Read(NodeActivityFile, Activity);
  Close(NodeActivityFile);
  clearparams;
  setparam(1, unix2ufmt(Activity.Started));
  setparam(2, cstrl(Level + 1));
  lprintn(1786);
  Days := (COMMON.ltime - Activity.Started) div 86400;
  if Days = 0 then Days := 1;
  for I := 0 to 23 do
  begin
    Percent[I] := Round(Activity.HourlyMinutes[I] / (Days * 60) * 100);
    if Percent[I] > 100 then Percent[I] := 100;
  end;
  Maximum := Percent[0];
  for I := 1 to 23 do
    if Percent[I] > Maximum then Maximum := Percent[I];
  Level := 0;
  repeat
    Inc(Level, 5);
  until Level >= Maximum;
  if Level < 100 then Level := Level + 5;
  Top := True;
  while Level > 0 do
  begin
    sprompt('`0F' + mnr(Level, 3) + ' `09');
    if Top then sprompt(aonoff(Graphics, #194, '+'))
    else sprompt(aonoff(Graphics, #181, '+') + '`0C');
    for I := 0 to 23 do
      if Percent[I] > Level - 5 then
        sprompt(aonoff(Top, '`0C', '') +
          aonoff(Graphics, ' '#219#219, ' ##') + aonoff(Top, '`09', ''))
      else if not Top then sprompt('   ')
      else if (I > 0) and (Percent[I - 1] > Level - 5) then
        sprompt(aonoff(Graphics, ' '#196#196, ' --'))
      else sprompt(aonoff(Graphics, #196#196#196, '---'));
    if Top then sprint(aonoff(Graphics, #196#191, '-.'))
    else sprint('`09' + aonoff(Graphics, ' '#179, ' |'));
    Dec(Level, 5);
    Top := False;
  end;
  sprompt('`0F  0 `09' + aonoff(Graphics, #193, '+'));
  for I := 1 to 24 do sprompt(aonoff(Graphics, #196#205#205, '-=='));
  sprint(aonoff(Graphics, #196#217, '-'''));
  lprintn(1788);
  lprintn(1789);
end;
{$I-}

{$I+}
{ Update pausemode and abort during zlog. }
procedure zlog;
var
  RecordData: HistoryRec;  { Data read from HistoryFile }
  Average: astr;  { Average for zlog }
  Index: Integer;  { Record position for HistoryFile }
  Saved: Byte;  { Saved for zlog }

  { Print history row and update Average. }
  procedure PrintHistoryRow;
  begin
    if RecordData.Calls > 0 then
      Average := mnr(RecordData.Active div RecordData.Calls, 4)
    else Average := '    ';
    print(RecordData.Date + ' ' + mnr(RecordData.Active, 5) + ' ' +
      mnr(RecordData.Calls, 4) + ' ' + percent(RecordData.Active, 1440) + ' ' +
      mnr(RecordData.NewUsers, 4) + ' ' + Average + ' ' +
      mnr(RecordData.PubPost, 4) + ' ' + mnr(RecordData.PrivPost, 4) + ' ' +
      mnr(RecordData.NetPost, 4) + ' ' + mnr(RecordData.CritErr, 4) + ' ' +
      mnr(RecordData.Uploads, 4) + ' ' + mnr(RecordData.UK, 5) + ' ' +
      mnr(RecordData.Downloads, 4) + ' ' + mnr(RecordData.DK, 5));
  end;

begin
  Saved := pausemode;
  pausemode := 3;
  OpenFile(HistoryFile, 64, SizeOf(RecordData));
  abort := False;
  lprintacr(LangStr(1795));
  lprintacr(LangStr(1796));
  lprintacr(LangStr(1797));
  Index := FileSize(HistoryFile) - 1;
  while (Index >= 0) and (not abort) do
  begin
    Seek(HistoryFile, Index);
    Read(HistoryFile, RecordData);
    PrintHistoryRow;
    Dec(Index);
  end;
  Close(HistoryFile);
  pausemode := Saved;
end;


{$I+}
{ Call OpenFile from inchistory. }
procedure inchistory(Item: Byte; Count: LongInt);
var
  RecordData: HistoryRec;  { Data read from HistoryFile }
  Index: Integer;  { Record position for HistoryFile }
begin
  OpenFile(HistoryFile, 66, SizeOf(RecordData));
  if FileSize(HistoryFile) = 0 then
  begin
    Close(HistoryFile);
    Exit;
  end;
  Index := FileSize(HistoryFile) - 1;
  Seek(HistoryFile, Index);
  Read(HistoryFile, RecordData);
  case Item of
    17: Inc(RecordData.Active, Count);
    18: Inc(RecordData.Calls, Count);
    19: Inc(RecordData.NewUsers, Count);
    20: Inc(RecordData.PubPost, Count);
    21: Inc(RecordData.PrivPost, Count);
    22: Inc(RecordData.NetPost, Count);
    23: Inc(RecordData.CritErr, Count);
    24:
      begin
        Inc(RecordData.Uploads, Count);
        Inc(SessionUploads, Count);
      end;
    25:
      begin
        Inc(RecordData.Downloads, Count);
        Inc(SessionDownloads, Count);
      end;
    26:
      begin
        Inc(RecordData.UK, Count);
        Inc(SessionUploadKB, Count);
      end;
    27:
      begin
        Inc(RecordData.DK, Count);
        Inc(SessionDownloadKB, Count);
      end;
    30..55: Inc(RecordData.UserBaud[Item - 30], Count);
  end;
  Seek(HistoryFile, Index);
  Write(HistoryFile, RecordData);
  Close(HistoryFile);
end;
{$I-}

{ Show logs and update Selection. }
procedure showlogs;
var
  LogMessage, Selection: String;  { Log message and selection for showlogs }
  DaysAgo: Byte;  { Days ago from value }
begin
  repeat
    lprintn(1800);
    dosdir(Config.LogsPath, 'SYSOP*.LOG', True);
    Selection := '';
    inputmain(LangStr(1801), Selection, ['0'..'9', LangChar(1802, 1)], 0, 3, 1, 0);
    DaysAgo := value(Selection);
    if (Selection <> '') and (Pos(LangChar($70A, 1), Selection) = 0) then
      if (DaysAgo >= 0) and (DaysAgo <= Config.BackSysOpLogs) then
      begin
        if DaysAgo = 0 then printfile(Config.LogsPath + 'sysop.log')
        else printfile(Config.LogsPath + 'sysop' + cstrl(DaysAgo) + '.log');
        if PrintfOk then lprintn(1803)
        else pausescr;
        if useron then
        begin
          LogMessage := '*> Viewed SysOp Log - ';
          if DaysAgo = 0 then LogMessage := LogMessage + 'Today''s'
          else LogMessage := LogMessage + cstrl(DaysAgo) + ' days ago';
          syslog(LogMessage);
        end;
      end;
  until HangUp or (Pos(LangChar($70A, 1), Selection) <> 0);
end;

end.
