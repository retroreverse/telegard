{ File descriptions and transfer tagging. }
unit FileTag;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

function fstatus(var Entry: FBRec): String;

procedure printfline(var Entry: FBRec; var Description: FileDescription; Name: String);
procedure showfile(var Entry: FBRec; var Description: FileDescription; Flag: Boolean);
procedure fbaseheader(Flag: Boolean);
procedure fbaselist(Flag: Boolean);
function filematch(var Entry: FBRec; var Description: FileDescription; Filter, Extra: String; Mode: Byte): Boolean;
procedure addtoqueue(var Entry: FBRec; var Description: FileDescription; Name: String;
  FreeRatio, ReadOnly: Boolean; Area: Integer);
function canupload(Name: astr): Boolean;
function candownload(Entry: FBRec; Verbose: Boolean): Boolean;
procedure checktrash(Name: astr; var Allowed: Boolean);
procedure fileprompt;
function descmatch(var Description: FileDescription; Filter: String): Boolean;
procedure printdesc(Prefix: Integer; var Entry: FBRec; var Description: FileDescription;
  Search: String);
function searchb(Name: String): Boolean;

type
  TFileEditAction = procedure(var Entry: FBRec; var First, Changed: Boolean);
  FileListEntry = record
    Name: String[12];  { +0x00 Name in FileListEntry }
    Area: Word;  { Area in FileListEntry }
  end;

var
  FileEditAction: TFileEditAction;  { File edit action in FILETAG }
  SortKey: Char;  { Sort key in FILETAG }
  ReverseSort: Boolean;  { Reverse sort flag }
  TargetArchive: Byte;  { Target archive in FILETAG }
  TargetExtension: String[3];  { Target extension in FILETAG }
  ArchiveOption: Boolean;  { Archive option flag }
  ArchiveOptionPad: Byte;  { Archive option pad in FILETAG }
  FileListOrdinal: Byte;  { File list ordinal in FILETAG }
  FileListCount: LongInt;  { File list count in FILETAG }
  FileListEntries: array[1..99] of FileListEntry;  { File list entries table }
  LeaveTagPrompt: Boolean;  { Leave tag prompt flag }

implementation

uses
  FILEEDIT, BBSUtil, FileUtil, FileQue, StrUtil, DosFile, Logon2, Common3,
  Crt, File1;

{ Report the file status. }
function fstatus(var Entry: FBRec): String;
var
  Status: String[50];  { Status from LangStr }
begin
  if not (Validated in Entry.FileStatus) then
    Status := LangStr(573) + ' '
  else
    Status := LangStr(572) + ' ';
  if not (Available in Entry.FileStatus) then
    Status := Status + LangStr(574) + ' ';
  if Offline in Entry.FileStatus then
    Status := Status + LangStr(575) + ' ';
  if Hatch in Entry.FileStatus then
    Status := Status + LangStr(576) + ' ';
  if FreeDL in Entry.FileStatus then
    Status := Status + LangStr(577) + ' ';
  if NoTime in Entry.FileStatus then
    Status := Status + LangStr(578) + ' ';
  fstatus := Status;
end;

{ Print description and update SavedColor. }
procedure printdesc(Prefix: Integer; var Entry: FBRec; var Description: FileDescription;
  Search: String);
var
  Index: Integer;  { Index for printdesc }
  Line: String;  { Line from mci }
  SavedColor: Byte;  { Saved color for printdesc }
begin
  SavedColor := CurCo;
  Index := 1;
  repeat
    Line := Description[(Index - 1) div 5 + 1].Lines[(Index - 1) mod 5 + 1];
    if Line <> '' then
    begin
      if Prefix > 0 then
        print(replicate(' ', Prefix) + Line)
      else
      begin
        setparam(1, highlight(Line, Search));
        Line := mci(LangStr(Abs(Prefix)));
        lprintacr(Line);
      end;
    end;
    Inc(Index);
  until (Line = '') or (Index > 25);
end;

{$I+}
{ Check trash using ULTRASH.TXT. }
procedure checktrash(Name: astr; var Allowed: Boolean);
var
  TrashFile: Text;  { File opened using Config.DataPath }
  Mask: String[15];  { Mask from align }
  Matches: Boolean;  { Matches flag for checktrash }
  Index: Integer;  { Index into Mask }
begin
  Assign(TrashFile, Config.DataPath + 'ULTRASH.TXT');
  OpenFile(TrashFile, -1, 0);
  if IOResult = 0 then
  begin
    while (not Eof(TrashFile)) and Allowed and (not HangUp) do
    begin
      ReadLn(TrashFile, Mask);
      if (Length(Mask) > 1) and (Mask[1] <> ';') then
      begin
        if Pos(';', Mask) > 0 then
          Delete(Mask, Pos(';', Mask), Length(Mask));
        Mask := align(sqoutsp(allcaps(Mask)));
        Index := 1;
        Matches := True;
        while (Index <= 12) and Matches do
        begin
          if Mask[Index] <> '?' then
            if Mask[Index] <> Name[Index] then
              Matches := False;
          Inc(Index);
        end;
        if Matches then
          Allowed := False;
      end;
    end;
    Close(TrashFile);
  end;
end;

{$I-}

{ Return Allowed after calling lprintn. }
function canupload(Name: astr): Boolean;
var
  Allowed: Boolean;  { Allowed from searchb }
begin
  Allowed := True;
  lprintn(671);
  if inbatch(True, Name) then
  begin
    lprintn(672);
    Allowed := False;
  end;
  if Allowed then
    if Config.MinSpaceUL > freek(exdrv(CurrentFileArea.Path)) then
    begin
      lprintn(669);
      Allowed := False;
    end;
  if Allowed then
    checktrash(Name, Allowed);
  if Allowed then
    if Config.SearchDup then
      Allowed := searchb(Name);
  if not Allowed then
    lprintn(673);
  canupload := Allowed;
end;

{ Check the download size and points against caller limits. }
function candownload(Entry: FBRec; Verbose: Boolean): Boolean;
var
  Rate, Seconds: LongInt;  { Rate and seconds for candownload }
  Password: String;  { Password for candownload }
  Allowed, OverLimit: Boolean;  { Allowed and over limit flag for candownload }

  { Update Allowed for candownload. }
  procedure Reject(MessageID: Word);
  begin
    if Allowed then
    begin
      lprintn(MessageID);
      if Verbose then lprintn(621);
    end;
    Allowed := False;
  end;

begin
  Allowed := True;
  if not aacs(CurrentFileArea.DLACS) then Reject($259);
  if (fbCDROM in CurrentFileArea.FStatus) and (CurrentFileArea.CDLabel <> '') then
    if drivelabel(CurrentFileArea.Path) <> CurrentFileArea.CDLabel then Reject(602);
  if inbatch(False, Entry.FileName) then Reject(603);
  if (not (Available in Entry.FileStatus)) and Allowed then
  begin
    if not aacs(Config.DLUnavail) then
      Reject(609)
    else
    begin
      lprintn(604);
      if not pynq(LangStr($25D), False) then Allowed := False;
    end;
  end;
  if (not (Validated in Entry.FileStatus)) and not aacs(Config.DLUnval) then
    Reject(610);
  if Offline in Entry.FileStatus then Reject(611);
  if Entry.PasswordCRC <> 0 then
  begin
    Password := '';
    lprintn(606);
    inputmain(LangStr(607), Password, [' '..#254], Ord(LangChar(343, 1)), 20, 1, 0);
    nl;
    if crc32str(Password) <> Entry.PasswordCRC then
    begin
      Reject(608);
      sl1('Incorrect password to download file "' + Entry.FileName + '".');
    end;
  end;
  if not exist(CurrentFileArea.Path + sqoutsp(Entry.FileName)) then Reject($264);
  if (not (fbNoRatio in CurrentFileArea.FStatus)) and (not (FreeDL in Entry.FileStatus)) then
  begin
    if not (fNoDailyRatio in ThisUser.AC) then
    begin
      if Config.DailyKRatio[ThisUser.SL] < Entry.Size div 1024 + ThisUser.TodayDK then Reject(613);
      if Config.DailyRatio[ThisUser.SL] <= ThisUser.TodayDL then Reject(616);
      if Config.DailyKRatio[ThisUser.SL] < batchsize(False) + Entry.Size div 1024 + ThisUser.TodayDK then
        Reject(614);
      if Config.DailyRatio[ThisUser.SL] <= ThisUser.TodayDL + numbatchfiles(False) then Reject(615);
    end;
    if (Config.DLCheckType = 1) and (not (fNoDLRatio in ThisUser.AC)) then
    begin
      if Config.DLRatio[ThisUser.SL] < ThisUser.Downloads then
      begin
        OverLimit := ThisUser.Uploads = 0;
        if not OverLimit then
          OverLimit := ThisUser.Downloads / ThisUser.Uploads > Config.DLRatio[ThisUser.SL];
        if OverLimit then Reject(618);
      end;
      if Config.DLKRatio[ThisUser.SL] < ThisUser.DK then
      begin
        OverLimit := ThisUser.UK = 0;
        if not OverLimit then
          OverLimit := ThisUser.DK / ThisUser.UK > Config.DLKRatio[ThisUser.SL];
        if OverLimit then Reject(617);
      end;
      if Config.DLRatio[ThisUser.SL] < ThisUser.Downloads + numbatchfiles(False) then
      begin
        OverLimit := ThisUser.Uploads = 0;
        if not OverLimit then
          OverLimit := (ThisUser.Downloads + numbatchfiles(False)) / ThisUser.Uploads > Config.DLRatio[ThisUser.SL];
        if OverLimit then Reject(619);
      end;
      if Config.DLKRatio[ThisUser.SL] < ThisUser.DK + batchsize(False) then
      begin
        OverLimit := ThisUser.UK = 0;
        if not OverLimit then
          OverLimit := (ThisUser.DK + batchsize(False)) / ThisUser.UK > Config.DLKRatio[ThisUser.SL];
        if OverLimit then Reject(620);
      end;
    end;
    if (Config.DLCheckType = 2) and (Entry.FilePoints > 0) and (not (fNoFilePts in ThisUser.AC)) then
    begin
      if Entry.FilePoints > ThisUser.FilePoints then Reject(622);
      if Entry.FilePoints > ThisUser.FilePoints + batchpoints(False) then Reject(622);
    end;
  end;
  if (not (NoTime in Entry.FileStatus)) and (not (fNoDLTime in ThisUser.AC)) then
  begin
    if spd = 'KB' then
      Rate := Modem.WaitBaud div 10
    else
      Rate := value(spd) div 10;
    if TransferRateBoost then Rate := Rate div 10 + Rate;
    Seconds := Entry.Size div Rate;
    if nsl < Seconds then Reject(623);
    if Seconds + batchtime(False) > nsl then Reject(624);
  end;
  candownload := Allowed;
end;

{ Add the selected file to the batch transfer queue. }
procedure addtoqueue(var Entry: FBRec; var Description: FileDescription; Name: String;
  FreeRatio, ReadOnly: Boolean; Area: Integer);
var
  QueueEntry: QueueRec;  { Working QueueRec record }
begin
  FillChar(QueueEntry, SizeOf(QueueEntry), 0);
  QueueEntry.FileName := Entry.FileName;
  QueueEntry.FileArea := Area;
  QueueEntry.Desc := Entry.Description;
  QueueEntry.Path := Name;
  QueueEntry.Points := Entry.FilePoints;
  QueueEntry.FileSize := Entry.Size;
  QueueEntry.FreeRatio := (FreeDL in Entry.FileStatus) or FreeRatio;
  QueueEntry.FreeTime := NoTime in Entry.FileStatus;
  QueueEntry.ReadOnly := ReadOnly;
  savebatchdesc(False, QueueEntry, QueueDescription(Description));
  batchinsert(False, QueueEntry);
end;

{ Update SavedArea and Lil during fbaselist. }
procedure fbaselist(Flag: Boolean);
var
  ReservedLine1, ReservedLine2: String; { preserve the original frame }
  SavedArea, Area, Displayed: Integer;  { Saved area, area and displayed for fbaselist }
  SavedMode: Byte;  { Saved mode for fbaselist }
  HasAccess, HeaderPrinted: Boolean;  { Has access and header printed flag for fbaselist }

  { Print headings and update Left. }
  procedure PrintHeadings(Wide, Scan: Boolean);
  var
    Left, Right: String[50];  { Left and right for PrintHeadings }
  begin
    Left := aonoff(Scan, LangStr(540), LangStr(543));
    Right := aonoff(Scan, LangStr(541), LangStr(544));
    if not Wide then
    begin
      lprint(Left);
      lprint(Right);
    end
    else
    begin
      lprint(Left + ' ' + Left);
      lprint(Right + ' ' + Right);
    end;
  end;

begin
  SavedArea := CurrentFileAreaNum;
  Lil := 0;
  Area := 0;
  Displayed := 0;
  HeaderPrinted := False;
  abort := False;
  SavedMode := pausemode;
  pausemode := 3;
  nl;
  clearparams;
  while (Area < maxulb) and (not abort) do
  begin
    loadfileboard(Area);
    HasAccess := fbaseac(Area);
    if (fbvisible in CurrentFileArea.FStatus) or HasAccess then
    begin
      if Flag and HasAccess then
        fiscan(Area);
      if not HeaderPrinted then
      begin
        if ThisUser.LineLen < 80 then
          PrintHeadings(False, Flag)
        else
          PrintHeadings(True, Flag);
        HeaderPrinted := True;
      end;
      if HasAccess then
        setparam(1, cstrl(cfbase(True, Area)))
      else
        setparam(1, '');
      if Flag then
      begin
        if not HasAccess then
          setparam(2, LangStr(539))
        else if CurrentFileScan.FileScan then
          setparam(2, LangStr(538))
        else
          setparam(2, LangStr(537));
        lpromptn(542);
      end
      else
        lpromptn(545);
      if ThisUser.LineLen < 80 then
        nl
      else if Odd(Displayed) then
        nl
      else
        sprompt(' ');
      wkey;
      Inc(Displayed);
    end;
    Inc(Area);
  end;
  if Displayed = 0 then
    lprintn(546)
  else if not abort then
    if Odd(Displayed) then
      nl;
  loadfileboard(SavedArea);
  pausemode := SavedMode;
end;

{ Update PrintfOk and Title during fbaseheader. }
procedure fbaseheader(Flag: Boolean);
var
  ReservedWidth, TextWidth, Indent: Integer; { original local layout }
  Title, Border: String;  { Title and border for fbaseheader }
begin
  if Flag then nlpause;
  if CurrentFileArea.InfoFile <> '' then
    printf(CurrentFileArea.InfoFile)
  else
    PrintfOk := True;
  if PrintfOk then
  begin
    Title := '`0E' + CurrentFileArea.Desc + '`0E #' +
      cstrl(cfbase(True, CurrentFileAreaNum));
    if fbNoRatio in CurrentFileArea.FStatus then
      Title := Title + LangStr(505);
    TextWidth := lennmci(Title);
    Indent := (ThisUser.LineLen - TextWidth) div 2;
    Title := replicate(' ', Indent) + Title;
    if okansi or okavatar then
      FillChar(Border[1], TextWidth + 2, #205)
    else
      FillChar(Border[1], TextWidth + 2, '=');
    Border[0] := Chr(TextWidth + 2);
    Border := replicate(' ', Indent - 1) + '`0F' + Border;
    nlpause;
    print(Border);
    print(mci(Title));
    print(Border);
    if Config.DLCheckType = 2 then
    begin
      lprintacr(LangStr(513));
      lprintacr(LangStr(514));
    end
    else
    begin
      lprintacr(LangStr(515));
      lprintacr(LangStr(516));
    end;
  end;
end;

{$I+}
{ Update Lil and SavedMode during fileprompt. }
procedure fileprompt;
var
  Index, PromptWidth, SavedColor: Byte;  { Index, prompt width and saved color for fileprompt }
  Key: Char;  { Key for fileprompt }
  SavedMode: Byte;  { Saved mode for fileprompt }
  Answer: String[75];  { Answer from cstrl }
  Token: String[15];  { Token for fileprompt }
  Number, ErrorCode, Separator, Comma: Integer;  { Number, error code, separator and comma for fileprompt }
  SavedArea: LongInt;  { Saved area for fileprompt }
  Action: Byte;  { Action for fileprompt }
begin
  Lil := 0;
  SavedMode := pausemode;
  pausemode := 1;
  NoSound;
  SavedColor := TextAttr;
  SavedArea := CurrentFileAreaNum;
  tleft;
  repeat
    PromptWidth := lennmci(mci(LangStr(584)));
    if Config.NodeCheck <= ltime - lastnodechk then
      if checknodemsg(NodeNumber) then nl;
    lpromptn(584);
    Lil := 0;
    onekcr := 0;
    onek(Key, LangStr(588) + #13);
    if Key = #13 then
    begin
      if okansi or okavatar then
      begin
        Answer := cstrl(PromptWidth);
        if outcom and (not HangUp) then
          if okansi then
          begin
            pr1(#27'[' + Answer + 'D');
            for Index := 1 to PromptWidth do pr1(' ');
            pr1(#27'[' + Answer + 'D');
          end
          else if okavatar then
            pr1(#25#8 + Chr(PromptWidth) + #25 + ' ' +
              Chr(PromptWidth + 1) + #25#8 + Chr(PromptWidth));
        if wantout then
        begin
          for Index := 1 to PromptWidth do Write(#8);
          for Index := 1 to PromptWidth do Write(' ');
          for Index := 1 to PromptWidth do Write(#8);
        end;
      end
      else
      begin
        for Index := 1 to PromptWidth do outchar(#8);
        for Index := 1 to PromptWidth do outchar(' ');
        for Index := 1 to PromptWidth do outchar(#8);
        if trapping then
        begin
          for Index := 1 to PromptWidth do Write(trapfile, #8);
          for Index := 1 to PromptWidth do Write(trapfile, ' ');
          for Index := 1 to PromptWidth do Write(trapfile, #8);
        end;
      end;
      SetC(SavedColor);
    end;
    if (Key = LangChar($24C, 4)) or (Key = LangChar($24C, 3)) then
    begin
      nl;
      Answer := '';
      Action := 5;
      if Key = LangChar(588, 4) then Action := 6;
      input(LangStr(589), Answer, 70, 1, 4);
      Answer := trim(Answer);
      nl;
      if Answer = '?' then
        printf('TAGHELP')
      else
        while (Length(Answer) > 0) and (not HangUp) do
        begin
          Separator := Pos(' ', Answer);
          Comma := Pos(',', Answer);
          if Separator = 0 then Separator := Comma;
          if (Comma <> 0) and (Comma < Separator) then Separator := Comma;
          if Separator <> 0 then
          begin
            Token := Copy(Answer, 1, Separator - 1);
            Delete(Answer, 1, Separator);
            Answer := ltrim(Answer);
          end
          else
          begin
            Token := Answer;
            Answer := '';
          end;
          Val(Token, Number, ErrorCode);
          if ErrorCode <> 0 then Number := 0;
          if (Number = 0) and (Token <> '') then
          begin
            if (Action = 5) and (Pos('.', Token) = 0) then Token := Token + '.*';
            Token := align(Token);
            filescan(Action, CurrentFileAreaNum, '', Token, False, False, False, True, True);
          end;
          if (Number > 0) and (Number <= FileListCount) then
            filescan(Action, FileListEntries[Number].Area, '', FileListEntries[Number].Name,
              False, False, False, False, True);
        end;
      nl;
      abort := False;
    end
    else if Key = LangChar(588, 2) then
      abort := True
    else if Key = LangChar(588, 1) then
    begin
      lprintn(585);
      lprintn(586);
      lprintn(587);
    end
    else if Key = LangChar(588, 5) then
    begin
      LeaveTagPrompt := True;
      nl;
    end
    else if Key = LangChar(588, 6) then
    begin
      fiscan(SavedArea);
      nl;
      nl;
      if CurrentFileArea.ScanType = 2 then
      begin
        CurrentFileScan.FileScan := True;
        lprintn(553);
      end
      else
      begin
        CurrentFileScan.FileScan := not CurrentFileScan.FileScan;
        if CurrentFileScan.FileScan then lprintn(554)
        else lprintn(555);
      end;
      savefscan;
      nl;
    end;
  until LeaveTagPrompt or (Key = #13) or (Key = LangChar($24C, 2)) or HangUp;
  pausemode := SavedMode;
  fiscan(SavedArea);
end;
{$I-}

{$I+}
{ Return Allowed after calling clearparams. }
function searchb(Name: String): Boolean;
var
  FirstDataRecord, Position, SavedArea: LongInt;  { First data record, position and saved area for searchb }
  SameName, Allowed: Boolean;  { Same name and allowed flag for searchb }
  FullName: String[12];  { Full name }
  IndexFile: file of FileIdxRec;  { File opened using Config.DataPath }
  Rec: FileIdxRec;  { Data read from IndexFile }
begin
  Position := 0;
  FullName := Name;
  Name := Copy(Name, 1, 9) + '???';
  clearparams;
  setparam(1, sqoutsp(FullName));
  setparam(2, sqoutsp(Name));
  Allowed := True;
  SavedArea := CurrentFileAreaNum;
  Position := FindFileIdx(FullName, False);
  if Position >= 0 then
  begin
    Allowed := False;
    setparam(3, sqoutsp(FullName));
    changefileboard(Position);
    if CurrentFileAreaNum = Position then lprintn(674);
  end
  else if Config.NoDupeExt then
  begin
    Position := FindFileMask(Name);
    Assign(IndexFile, Config.DataPath + 'FILES.IDX');
    OpenFile(IndexFile, 64, SizeOf(FileIdxRec));
    Read(IndexFile, Rec);
    FirstDataRecord := Rec.FileBase;
    if Position >= 0 then
    begin
      SameName := True;
      while (not HangUp) and SameName and (not Eof(IndexFile)) and Allowed do
      begin
        Seek(IndexFile, Position);
        Read(IndexFile, Rec);
        SameName := fit(Rec.FileName, Name);
        if SameName and (Rec.FileBase >= 0) then
        begin
          changefileboard(Rec.FileBase);
          if CurrentFileAreaNum = Rec.FileBase then
          begin
            setparam(3, sqoutsp(Rec.FileName));
            lprintn(674);
            Allowed := pynq(LangStr(675), False);
          end
          else
            Allowed := False;
        end;
        Inc(Position);
      end;
    end;
    if Position = -3 then
    begin
      Seek(IndexFile, FirstDataRecord);
      while (not HangUp) and ((not Eof(IndexFile)) and Allowed) do
      begin
        Read(IndexFile, Rec);
        if (Rec.FileBase >= 0) and fit(Rec.FileName, Name) then
        begin
          changefileboard(Rec.FileBase);
          if CurrentFileAreaNum = Rec.FileBase then
          begin
            setparam(3, sqoutsp(Rec.FileName));
            lprintn(674);
            Allowed := pynq(LangStr(675), False);
          end
          else
            Allowed := False;
        end;
      end;
    end;
    Close(IndexFile);
  end;
  loadfileboard(SavedArea);
  searchb := Allowed;
end;
{$I-}

{ Search the description for a match. }
function descmatch(var Description: FileDescription; Filter: String): Boolean;
var
  Found: Boolean;  { Indicates a matching entry }
  Line: String;  { Line from allcaps }
  Index: Integer;  { Index for descmatch }
begin
  Found := False;
  Index := 1;
  repeat
    Line := allcaps(Description[(Index - 1) div 5 + 1].Lines[(Index - 1) mod 5 + 1]);
    if Pos(Filter, Line) > 0 then
      Found := True;
    Inc(Index);
  until (Line = '') or (Index > 25) or Found;
  descmatch := Found;
end;

{ Return Matches. }
function filematch(var Entry: FBRec; var Description: FileDescription; Filter, Extra: String;
  Mode: Byte): Boolean;
var
  Matches: Boolean;  { Matches from aacs }
begin
  Matches := aacs(Config.SeeUnval) or (Validated in Entry.FileStatus);
  if Matches then
    case Mode of
      0, 2:
        if Filter <> '' then
          Matches := fit(Entry.FileName, Filter)
        else if Extra <> '' then
          Matches := (Pos(Extra, Entry.FileName) <> 0)
            or (Pos(Extra, allcaps(Entry.Description)) <> 0)
            or descmatch(Description, Extra);
      1:
        Matches := (Entry.ULDate >= newdate) or not (Validated in Entry.FileStatus);
    end;
  filematch := Matches;
end;

{ Print fline and update Listing. }
procedure printfline(var Entry: FBRec; var Description: FileDescription; Name: String);
var
  Listing: String[125];  { Listing from LangStr }
begin
  clearparams;
  setparam(1, zeropad(FileListOrdinal, 2));
  setparam(2, highlight(Entry.FileName, Name));
  if Entry.Size > 999999 then
    setparam(3, cstrl(Entry.Size div 1000000) + LangChar(98, 1) +
      zeropad(Entry.Size mod 1000000 div 10000, 2) + 'MB')
  else
    setparam(3, FormatNumber(Entry.Size, 0));
  if Entry.Size > 10000000 then
    setparam(4, cstrl(Round(Entry.Size / 1000000)) + 'M')
  else if Entry.Size > 1000000 then
    setparam(4, cstrl(Entry.Size div 1000000) + LangChar(98, 1) +
      cstrl(Entry.Size mod 1000000 div 100000) + 'M')
  else
    setparam(4, cstrl(Entry.Size div 1024) + 'K');
  setparam(5, cstrl(Entry.FilePoints));
  setparam(6, unix2ufmt(Entry.FileDate));
  setparam(7, aonoff(Entry.ULDate > newdate, LangStr(518), ''));
  setparam(8, aonoff(inbatch(False, Entry.FileName), LangStr(517), ''));
  setparam(9, highlight(Entry.Description, Name));
  if not (Available in Entry.FileStatus) then
    Listing := LangStr(524)
  else if not (Validated in Entry.FileStatus) then
    Listing := LangStr(523)
  else if Offline in Entry.FileStatus then
  begin
    Listing := LangStr(522);
    setparam(1, '  ');
  end
  else if Config.DLCheckType = 2 then
    Listing := LangStr(521)
  else
    Listing := LangStr(520);
  lprintacr(Listing);
  printdesc(-526, Entry, Description, Name);
  if aacs(CurrentFileArea.NameACS) and Config.ShowULName then
  begin
    setparam(1, Entry.Uploader);
    setparam(2, unix2ufmt(Entry.ULDate));
    setparam(3, unix2ufmt(Entry.DLDate));
    setparam(4, cstrl(Entry.Downloads));
    lprintacr(LangStr(525));
  end;
  if FreeDL in Entry.FileStatus then
    lprintacr(LangStr(527));
  if NoTime in Entry.FileStatus then
    lprintacr(LangStr(528));
  if Entry.PasswordCRC <> 0 then
    lprintacr(LangStr(529));
end;

{ Show file and update abort. }
procedure showfile(var Entry: FBRec; var Description: FileDescription; Flag: Boolean);
var
  Indent: Integer;  { Indent from lennmci }
begin
  abort := False;
  sprint(aonoff(Flag, '`071. ', '') + LangStr(560) + Entry.FileName);
  sprint(aonoff(Flag, '`072. ', '') + LangStr(561) + Entry.Description);
  Indent := lennmci(LangStr(561));
  if Flag then Inc(Indent, 3);
  printdesc(Indent, Entry, Description, '');
  sprint(aonoff(Flag, '`073. ', '') + LangStr(562) + unix2ufmt(Entry.FileDate));
  sprint(aonoff(Flag, '`074. ', '') + LangStr(563) + FormatNumber(Entry.Size, 0) +
    ' ' + aonoff(Entry.Size = 1, LangStr(86), LangStr(87)));
  if (Entry.FilePoints > 0) or Flag then
    lprint(aonoff(Flag, '`075. ', '') + LangStr(564) + cstrl(Entry.FilePoints) +
      ' ' + aonoff(Entry.FilePoints = 1, LangStr(88), LangStr(89)));
  sprint(aonoff(Flag, '`076. ', '') + LangStr(565) +
    aonoff(aacs(CurrentFileArea.NameACS), LangStr(566) + Entry.Uploader +
      LangStr(567), LangStr(568)) + unix2ufmt(Entry.ULDate));
  sprint(aonoff(Flag, '`077. ', '') + LangStr(569) + cstrl(Entry.Downloads) +
    ' ' + aonoff(Entry.Downloads = 1, LangStr(92), LangStr(93)) +
    LangStr(570) + unix2ufmt(Entry.DLDate));
  if Flag then
  begin
    sprint('`078. ' + LangStr(571) + fstatus(Entry));
    sprint('`079. ' + LangStr(579) +
      aonoff(Entry.PasswordCRC = 0, LangStr(9), LangStr(85)));
  end;
end;

end.
