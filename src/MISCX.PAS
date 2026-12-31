{ Daily maintenance, bulletins and BBS listings. }
unit MISCX;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure abbs(Name: String);
procedure editbbs(Name: String);
procedure ShowBBSListing(Listing: BBSListRec; Edit: Boolean);
procedure Bulletins(Spec: String);
procedure StripTildes(var S: String);
procedure CleanBBSListing(var Listing: BBSListRec);
procedure DailyMaintenance;
procedure listbbs(Name: String);

implementation

uses
  MENUS2, Common3, FileUtil, Dos, TimeJunk, Misc1, Script;

{ The 2.5 logon1st rotation and summary now run separately from logon. }
{ Access SYSOP.LOG and SYSOP1.LOG. }
procedure DailyMaintenance;
var
  PreviousTime: LongInt;  { Previous time for DailyMaintenance }
  Index, Start: Integer;  { Index and start for DailyMaintenance }
  LogFile: Text;  { File opened using Config.LogsPath }
  Caller: LCallers;  { Data read from LastOnFile }
  SwapFile: SearchRec;  { Working SearchRec record }
  PackedTime: Dos.DateTime;  { Packed time for DailyMaintenance }
  SwapTime: DateTimeRec;  { Working DateTimeRec record }
begin
  OpenFile(HistoryFile, 18, SizeOf(HistoryRec));
  {$I+}
  if FileSize(HistoryFile) > 0 then
  begin
    Seek(HistoryFile, FileSize(HistoryFile) - 1);
    Read(HistoryFile, History);
    if History.Date = stime then
    begin
      Close(HistoryFile);
      Exit;
    end;
  end;

  Assign(LogFile, Config.LogsPath + 'SYSOP' + cstrl(Config.BackSysOpLogs) + '.LOG');
  {$I-} Erase(LogFile); {$I+}
  Index := IOResult;
  for Start := Config.BackSysOpLogs - 1 downto 1 do
    if exist(Config.LogsPath + 'SYSOP' + cstrl(Start) + '.LOG') then
    begin
      Assign(LogFile, Config.LogsPath + 'SYSOP' + cstrl(Start) + '.LOG');
      Rename(LogFile, Config.LogsPath + 'SYSOP' + cstrl(Start + 1) + '.LOG');
    end;
  if FileSize(HistoryFile) <> 0 then
  begin
    Seek(HistoryFile, FileSize(HistoryFile) - 1);
    Read(HistoryFile, History);
    sl1('' + '');
    sl1('Total time on........: ' + cstrl(History.Active));
    sl1('Percent of activity..: ' + sqoutsp(percent(History.Active, 1440))
                   + ' (' + cstrl(History.Calls) + ' calls)');
    sl1('New users............: ' + cstrl(History.NewUsers));
    sl1('Public posts.........: ' + cstrl(History.PubPost));
    sl1('Private posts........: ' + cstrl(History.PrivPost));
    sl1('Netmail posts........: ' + cstrl(History.NetPost));
    sl1('Critical Errors......: ' + cstrl(History.CritErr));
    sl1('Downloads (#/k)......: ' + cstrl(History.Downloads) + '-' + cstrl(History.DK) + 'k');
    sl1('Uploads (#/k)........: ' + cstrl(History.Uploads) + '-' + cstrl(History.UK) + 'k');
  end;
  OpenSysOpLog;
  Assign(LogFile, Config.LogsPath + 'SYSOP.LOG');
  Rename(LogFile, Config.LogsPath + 'SYSOP1.LOG');
  FillChar(History, SizeOf(History), 0);
  History.Date := stime;
  Seek(HistoryFile, FileSize(HistoryFile));
  Write(HistoryFile, History);
  Close(HistoryFile);

  OpenFile(LastOnFile, 18, SizeOf(LCallers));
  Start := FileSize(LastOnFile) - 1;
  for Index := Integer(FileSize(LastOnFile) - 1) downto 0 do
  begin
    Seek(LastOnFile, Index);
    Read(LastOnFile, Caller);
    if rtime - LongInt(Config.LastCallers) * 24 * 60 * 60 < Caller.LogonTime then Start := Index;
  end;
  if Start > 0 then
  begin
    for Index := Start to Integer(FileSize(LastOnFile) - 1) do
    begin
      Seek(LastOnFile, Index);
      Read(LastOnFile, Caller);
      Seek(LastOnFile, Index - Start);
      Write(LastOnFile, Caller);
    end;
    Truncate(LastOnFile);
  end;
  Close(LastOnFile);

  FindFirst(Config.SwapPath + '*.SWP', $2A, SwapFile);
  while DosError = 0 do
  begin
    UnpackTime(SwapFile.Time, PackedTime);
    Move(PackedTime, SwapTime, SizeOf(PackedTime));
    if dt2unix(SwapTime) < ltime - 172800 then
      kill(Config.SwapPath + SwapFile.Name);
    FindNext(SwapFile);
  end;
  runscript('DAYSTART', False);
  {$I-}
end;

{ Update Spec and MenuName during Bulletins. }
procedure Bulletins(Spec: String);
var
  MenuName, Prefix, Choice: String;  { Menu name, prefix and choice for Bulletins }
  MaxLen: Integer;  { Maximum permitted length }
begin
  nl;
  if Spec = '' then
    if Config.BulletPrefix = '' then Spec := 'bulletin;bullet'
    else Spec := 'bulletin;' + Config.BulletPrefix;
  if Pos(';', Spec) > 0 then
  begin
    MenuName := Copy(Spec, 1, Pos(';', Spec) - 1);
    Prefix := Copy(Spec, Pos(';', Spec) + 1, Length(Spec));
  end
  else
  begin
    MenuName := Spec;
    Prefix := Spec;
  end;
  printf(MenuName);
  if not PrintfOk then
    repeat
      MaxLen := 8 - Length(Prefix);
      if MaxLen >= 1 then
      begin
        Choice := '';
        input(LangStr(1746), Choice, MaxLen, 1, 0);
        Choice := sqoutsp(Choice);
        if not HangUp and (Choice <> '') then
          if Choice = '?' then printf(MenuName)
          else printf(Prefix + Choice);
      end
      else Choice := '';
    until (Choice = '') or HangUp;
end;

{ Show BBS listing using clearparams. }
procedure ShowBBSListing(Listing: BBSListRec; Edit: Boolean);
begin
  clearparams;
  setparam(1, Listing.Phone);
  setparam(2, Listing.Name);
  setparam(3, Listing.Speed);
  setparam(4, Listing.Software);
  setparam(5, Listing.Description);
  setparam(6, Listing.Sysop);
  setparam(7, unix2fmt(Listing.FirstDate, ThisUser.DateFmt) + ' ' + ctime(Listing.FirstDate));
  setparam(8, unix2fmt(Listing.LastEdit, ThisUser.DateFmt) + ' ' + ctime(Listing.LastEdit));
  setparam(9, Listing.Editor);
  if not Edit then lprintacr(LangStr($6CC))
  else lprintacr(LangStr(1741));
end;

{ List BBS and update abort. }
procedure listbbs(Name: String);
var
  Listing: BBSListRec;  { Data read from ListingFile }
  ListingFile: file of BBSListRec;  { File opened using Config.DataPath }
  Edit: Boolean;  { Edit from pynq }
  SavedPause: Byte;  { Saved pause for listbbs }
begin
  abort := False;
  Name := stripext(Name);
  if Name = '' then Name := 'BBSLIST';
  Assign(ListingFile, Config.DataPath + Name + '.BBS');
  OpenFile(ListingFile, 64, SizeOf(BBSListRec));
  if IOResult = 2 then lprintn(1742)
  else
  begin
    SavedPause := pausemode;
    pausemode := 3;
    nl;
    Edit := pynq(LangStr(1739), False);
    nl;
    printf('BBSLVIEW');
    abort := False;
    {$I+}
    while not Eof(ListingFile) and not abort and not HangUp do
    begin
      Read(ListingFile, Listing);
      if Listing.Phone = '**COMMENT**' then
        print('`0E' + Listing.Name + Listing.Description + Listing.Sysop)
      else ShowBBSListing(Listing, Edit);
    end;
    pausemode := SavedPause;
    Close(ListingFile);
    {$I-}
    nl;
  end;
end;

{ Strip tildes using Delete. }
procedure StripTildes(var S: String);
begin
  while Pos('~', S) > 0 do
    Delete(S, Pos('~', S), 1);
end;

{ Call StripTildes from CleanBBSListing. }
procedure CleanBBSListing(var Listing: BBSListRec);
begin
  StripTildes(Listing.Name);
  StripTildes(Listing.Description);
  StripTildes(Listing.Sysop);
  StripTildes(Listing.Speed);
  StripTildes(Listing.Software);
end;

{ Edit BBS and update Name. }
procedure editbbs(Name: String);
var
  Current, Edited: BBSListRec;  { Working BBSListRec record }
  ListingFile: file of BBSListRec;  { File opened using Config.DataPath }
  Found: Boolean;  { Indicates a matching entry }
  Index: Integer;  { Record position for ListingFile }
begin
  Name := stripext(Name);
  if Name = '' then Name := 'BBSLIST';
  Assign(ListingFile, Config.DataPath + Name + '.BBS');
  OpenFile(ListingFile, 66, SizeOf(BBSListRec));
  if IOResult = 2 then
  begin
    {$I+} Rewrite(ListingFile); {$I-}
  end;
  {$I+} Close(ListingFile); {$I-}
  nl;
  Found := False;
  FillChar(Edited, SizeOf(Edited), 0);
  inputphone(LangStr(1743), Edited.Phone, 2);
  nl;
  OpenFile(ListingFile, 64, SizeOf(BBSListRec));
  Index := 0;
  {$I+}
  if Edited.Phone <> '' then
    while not Found and not Eof(ListingFile) do
    begin
      Seek(ListingFile, Index);
      Read(ListingFile, Current);
      if Edited.Phone = Current.Phone then Found := True;
      Inc(Index);
    end;
  Close(ListingFile);
  {$I-}
  if Found then
  begin
    Edited := Current;
    ShowBBSListing(Edited, True);
    if (allcaps(ThisUser.Name) <> Edited.Editor) and not cso then
      lprintn(1744)
    else
    begin
      input(LangStr(1730), Edited.Name, 30, 0, 0);
      input(LangStr(1731), Edited.Description, 30, 0, 0);
      input(LangStr(1732), Edited.Sysop, 30, 0, 0);
      input(LangStr(1733), Edited.Speed, 4, 0, 0);
      input(LangStr(1734), Edited.Software, 8, 1, 0);
      CleanBBSListing(Edited);
      Edited.LastEdit := ltime;
      nl;
      ShowBBSListing(Edited, True);
      if pynq(LangStr(1738), False) then
      begin
        OpenFile(ListingFile, 65, SizeOf(BBSListRec));
        {$I+}
        Seek(ListingFile, Index - 1);
        Write(ListingFile, Edited);
        Close(ListingFile);
        {$I-}
        sl1('Edited BBS List (' + Name + '): ');
        sl1('"' + mln(Edited.Phone, 20) + ' ' + mln(Edited.Name, 30) +
                       ' [' + mln(Edited.Speed, 4) + '] (' + Edited.Software + ')');
        sl1('     ED: ' + mln(Edited.Description, 30) + ' SN: ' + Edited.Sysop + '"');
      end;
    end;
  end
  else if Edited.Phone <> '' then lprintn(1745);
  nl;
end;

{ Update Name and AddComment during abbs. }
procedure abbs(Name: String);
var
  Current, Added: BBSListRec;  { Working BBSListRec record }
  ListingFile: file of BBSListRec;  { File opened using Config.DataPath }
  AddComment, UseOwnPhone, Duplicate: Boolean;  { Add comment, use own phone and duplicate flag for abbs }
  Comment: String;  { Comment for abbs }
begin
  Name := stripext(Name);
  if Name = '' then Name := 'BBSLIST';
  Assign(ListingFile, Config.DataPath + Name + '.BBS');
  OpenFile(ListingFile, 66, SizeOf(BBSListRec));
  if IOResult = 2 then
  begin
    {$I+} Rewrite(ListingFile); {$I-}
  end;
  {$I+} Close(ListingFile); {$I-}
  nl;
  if pynq(LangStr(1725), False) then
  begin
    FillChar(Added, SizeOf(Added), 0);
    AddComment := cso;
    if AddComment then AddComment := pynq(LangStr(1735), False);
    if AddComment then
    begin
      nl;
      Added.Phone := '**COMMENT**';
      Comment := '';
      input(LangStr(1737), Comment, 90, 0, 2);
      Added.Name := Copy(Comment, 1, 30);
      Added.Description := Copy(Comment, 31, 30);
      Added.Sysop := Copy(Comment, 61, 30);
      nl;
      lprint('`0E' + Added.Name + Added.Description + Added.Sysop);
      nl;
      if pynq(LangStr(1738), False) then
      begin
        OpenFile(ListingFile, 65, SizeOf(BBSListRec));
        {$I+}
        Seek(ListingFile, FileSize(ListingFile));
        Write(ListingFile, Added);
        Close(ListingFile);
        {$I-}
        sl1('Added comment to BBS List (' + Name + '): ');
        sl1('"' + Comment + '"');
      end;
    end
    else
    begin
      printf('BBSLADD');
      nl;
      Added.Phone := '';
      UseOwnPhone := pynq(LangStr(1726), True);
      nl;
      if UseOwnPhone then inputphone(LangStr(1727), Added.Phone, 1)
      else inputphone(LangStr(1728), Added.Phone, 2);
      nl;
      Duplicate := False;
      OpenFile(ListingFile, 64, SizeOf(BBSListRec));
      {$I+}
      while not Eof(ListingFile) do
      begin
        Read(ListingFile, Current);
        if Added.Phone = Current.Phone then Duplicate := True;
      end;
      Close(ListingFile);
      {$I-}
      if Duplicate or (Added.Phone = '') or (Added.Phone = '**COMMENT**') then
      begin
        if Duplicate then lprintn(1729);
        if Added.Phone = '**COMMENT**' then lprintn(1736);
      end
      else
      begin
        input(LangStr(1730), Added.Name, 30, 0, 0);
        input(LangStr(1731), Added.Description, 30, 0, 0);
        input(LangStr(1732), Added.Sysop, 30, 0, 0);
        input(LangStr(1733), Added.Speed, 4, 0, 0);
        input(LangStr(1734), Added.Software, 8, 1, 0);
        CleanBBSListing(Added);
        Added.FirstDate := ltime;
        Added.LastEdit := ltime;
        Added.Editor := allcaps(ThisUser.Name);
        nl;
        ShowBBSListing(Added, True);
        if pynq(LangStr(1738), False) then
        begin
          OpenFile(ListingFile, 65, SizeOf(BBSListRec));
          {$I+}
          Seek(ListingFile, FileSize(ListingFile));
          Write(ListingFile, Added);
          Close(ListingFile);
          {$I-}
          sl1('Added to BBS List (' + Name + '): ');
          sl1('"' + mln(Added.Phone, 20) + ' ' + mln(Added.Name, 30) +
                         ' ' + '[' + mln(Added.Speed, 4) + '] (' + Added.Software + ')');
          sl1('     ED: ' + mln(Added.Description, 30) + ' SN: ' + Added.Sysop + '"');
        end;
      end;
    end;
  end;
  nl;
end;

end.
