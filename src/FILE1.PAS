unit FILE1;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure checkdszlog(Upload: Boolean; ListName, FileName: String; ProtocolKey: Char; var Success: Boolean);

procedure selectprotocol(Download: Boolean; var ProtocolKey: Char);
procedure filepassword(var Entry: FBRec; var Changed: Boolean);

procedure batchdl;

procedure iul(S: String);

procedure execbatch(var Success: Boolean; FileName: String; ProtocolKey: Char; var Started, Finished: LongInt);
procedure send1(Path, Name: String; Size, Points: LongInt;
  Listed, CDROM: Boolean; Protocol: Char; var Finished: Boolean);
procedure filescan(Action: Byte; Area: LongInt; Filter, Name: String;
  NewOnly, FullScan, Quiet, Wildcard, Tag: Boolean);

{ Implementation entry points exposed for the Exhume match driver. }
procedure PrepareUpload(var Passed, Converted: Boolean; var ConversionTime: LongInt;
  var Entry: FBRec; var Description: FileDescription);
procedure ProcessBatchUploads(Elapsed: LongInt; ProtocolKey: Char; LogName: String);
function ExpandProtocolCommand(Command, Name: String; ProtocolKey: Char): String;
function CanDownloadQueue: Boolean;
procedure RunDownloadProtocol(FileName: String; ProtocolKey: Char;
  var Started, Finished: LongInt; var ErrorLevel: Integer);
procedure UpdateDownloadRecord(Area: LongInt; Name: String);
procedure PrepareDownload(CDROM: Boolean; Path, Name: String;
  var Source: String; var Finished: Boolean);
procedure RunDownloadQueue(ProtocolKey: Char);
procedure RunUploadQueue(ProtocolKey: Char);
procedure ReadUploadDescription(var Name: String; var Entry: FBRec;
  var Description: FileDescription; var Area: Integer);
procedure BrowseDownload(Entry: FBRec; Description: FileDescription);

implementation

uses
  SYSOP11, Common1, Common3, ProtList, FileUtil, FileTag, FileQue, Doors,
  Logon2, ArcView, CUser, FileCopy, FileEdit, Dos, DosFile, TimeJunk;

const
  LocalDownloadPath: String[75] = '';
  SavedDownloadPath: String[41] = '';

{$I-}
procedure filescan(Action: Byte; Area: LongInt; Filter, Name: String;
  NewOnly, FullScan, Quiet, Wildcard, Tag: Boolean);
var
  PreviousFound, Found: Boolean;
  SavedPause: Integer;
  FoundArea, SavedArea: LongInt;
  Mode: Byte;
  Entry: FBRec;
  Description: FileDescription;
  SavedCount, SavedBytes: LongInt;

  procedure ScanOneArea(ScanArea: Integer);
  var
    Index, Count, Bytes, Matches: LongInt;
    Key: Char;
  begin
    Matches := 0;
    Bytes := 0;
    LeaveTagPrompt := False;
    if abort then Exit;
    if NewOnly then
      if PreviousFound then nlpause;
    if NewOnly then statline(LangStr($1F8));
    fiscan(ScanArea);
    countfiles;
    OpenFile(FileBase, $42, SizeOf(FBRec));
    Count := FileSize(FileBase);
    Close(FileBase);
    for Index := 1 to Count do
    begin
      if HangUp or abort or LeaveTagPrompt then Break;
      OpenFile(FileBase, $42, SizeOf(FBRec));
      if Index > FileSize(FileBase) then
      begin
        Close(FileBase);
        Break;
      end;
      Seek(FileBase, Index - 1);
      Read(FileBase, Entry);
      Close(FileBase);
      wkey;
      if Action = 2 then loadfdesc(Entry, Description);
      if filematch(Entry, Description, Name, Filter, Mode) then
      begin
        if ((Action <> 5) and (Action <> 6)) and not (Offline in Entry.FileStatus) then
        begin
          FileListOrdinal := FileListOrdinal mod 99 + 1;
          Inc(FileListCount);
          FileListEntries[FileListOrdinal].Area := CurrentFileAreaNum;
          FileListEntries[FileListOrdinal].Name := Entry.FileName;
        end;
        if Action <> 2 then loadfdesc(Entry, Description);
        Inc(Matches);
        if not (Offline in Entry.FileStatus) then Inc(Bytes, Entry.Size);
        nextpause := 2;
        if (Matches = 1) and FullScan then fbaseheader(Boolean(Mode));
        nextpause := $FF;
        clearparams;
        setparam(1, Entry.FileName);
        if not abort then
          case Action of
            0, 1, 2, 7: printfline(Entry, Description, Filter);
            3:
              begin
                printfline(Entry, Description, Filter);
                lpromptn($272);
                onek(Key, LangStr($273) + #13);
                if LangChar($273, 3) = Key then abort := True
                else if LangChar($273, 1) = Key then BrowseDownload(Entry, Description);
                if (Pos('*', Name) = 0) and (Pos('?', Name) = 0) then abort := True;
              end;
            4:
              begin
                printfline(Entry, Description, Filter);
                lpromptn($274);
                onek(Key, LangStr($275) + #13);
                if LangChar($275, 3) = Key then abort := True
                else if LangChar($275, 1) = Key then
                  if candownload(Entry, True) then
                    addtoqueue(Entry, Description, CurrentFileArea.Path,
                      fbNoRatio in CurrentFileArea.FStatus, fbCDROM in CurrentFileArea.FStatus, CurrentFileAreaNum);
                if (Pos('*', Name) = 0) and (Pos('?', Name) = 0) then abort := True;
              end;
            5:
              if DownloadCount = 20 then
              begin
                lprintn($271);
                abort := True;
              end
              else
              begin
                lpromptn($257);
                if candownload(Entry, False) then
                  addtoqueue(Entry, Description, CurrentFileArea.Path,
                    fbNoRatio in CurrentFileArea.FStatus, fbCDROM in CurrentFileArea.FStatus, CurrentFileAreaNum);
                if (Pos('*', Name) = 0) and (Pos('?', Name) = 0) then abort := True;
              end;
            8:
              begin
                nlpause;
                nlpause;
                showfile(Entry, Description, False);
                nl;
                if pynq(LangStr($337), False) then
                  viewarc(CurrentFileArea.Path + sqoutsp(Name));
                abort := True;
              end;
            6:
              begin
                nl;
                if Offline in Entry.FileStatus then lprintn($312)
                else viewarc(CurrentFileArea.Path + sqoutsp(Name));
                abort := True;
              end;
          end;
      end;
    end;
    clearparams;
    setparam(1, cstrl(Matches));
    setparam(2, cstrl(Bytes));
    if ((not HangUp) and (not abort)) and (Matches > 0) then
      if Mode = 0 then lprintacr(LangStr($213))
      else lprintacr(LangStr($212));
    if (((Matches > 0) and Config.PauseBefore) and (pausemode = 2)) and (not abort) then pausescr;
    PreviousFound := Matches > 0;
    Found := (Matches > 0) or Found;
  end;

  procedure ScanOtherAreas(SkipArea: LongInt);
  var
    Number: LongInt;
  begin
    if abort then Exit;
    Number := 0;
    repeat
      changefileboard(Number);
      if ((CurrentFileAreaNum = Number) and (Number <> SkipArea)) and
        ((not (fbCDROM in CurrentFileArea.FStatus)) or (Action <> 0)) then
      begin
        fiscan(Number);
        if CurrentFileScan.FileScan or Tag then ScanOneArea(Number);
        wkey;
      end;
      Inc(Number);
    until (Number >= maxulb) or abort or HangUp;
  end;

begin
  abort := False;
  Found := False;
  LeaveTagPrompt := False;
  PreviousFound := False;
  SavedArea := CurrentFileAreaNum;
  SavedPause := pausemode;
  SavedBytes := FileAreaBytes;
  SavedCount := FileAreaCount;
  if ((Action <> 5) and (Action <> 6)) and (Action <> 8) then
  begin
    FileListOrdinal := 0;
    FileListCount := 0;
  end;
  if (Action < 3) or (Action = 7) then pausemode := 2;
  changefileboard(Area);
  if CurrentFileAreaNum <> Area then Exit;
  lil := 0;
  if Action = 0 then Mode := 1
  else if Action = 7 then Mode := 0
  else Mode := 2;
  if NewOnly then nl;
  statline('');
  if Wildcard then
  begin
    if Action <> 0 then
    begin
      Area := CurrentFileAreaNum;
      if ((Action <> 2) and (Pos('*', Name) = 0)) and (Pos('?', Name) = 0) then
      begin
        FoundArea := FindFileIdx(Name, False);
        if FoundArea >= 0 then
        begin
          changefileboard(FoundArea);
          if CurrentFileAreaNum = FoundArea then ScanOneArea(CurrentFileAreaNum);
        end;
      end
      else
      begin
        ScanOneArea(CurrentFileAreaNum);
        ScanOtherAreas(Area);
      end;
    end
    else ScanOtherAreas(-1);
  end
  else ScanOneArea(CurrentFileAreaNum);
  if ((Found and not Config.PauseBefore) and (pausemode = 2)) and (not abort) then
  begin
    nl;
    pausescr;
  end;
  if (not Found) and (not abort) then
  begin
    if not Quiet then sprompt('`0B' + align(Name) + '  `07')
    else nl;
    if Action = 0 then lprintn($214)
    else lprintn($215);
  end;
  pausemode := SavedPause;
  if Quiet then nl;
  fiscan(SavedArea);
  FileAreaCount := SavedCount;
  FileAreaBytes := SavedBytes;
end;

{$I+}
procedure checkdszlog(Upload: Boolean; ListName, FileName: String;
  ProtocolKey: Char; var Success: Boolean);
var
  Log: Text;
  ResultCode, Line: String;
  I: Integer;
begin
  LoadProtocol(ProtocolKey);
  FileName := allcaps(stripname(sqoutsp(FileName)));
  Success := False;
  Assign(Log, ListName);
  OpenFile(Log, -1, 0);
  case IOResult of
    0:
      begin
        while (not Success) and (not EOF(Log)) do
        begin
          ReadLn(Log, Line);
          if allcaps(stripname(extractword(Line, Protocol.LogPF))) = FileName then
          begin
            ResultCode := extractword(Line, Protocol.LogPR);
            if Upload then
              for I := 1 to 3 do
                if Protocol.ULCode[I] = ResultCode then Success := True;
            if not Upload then
              for I := 1 to 3 do
                if Protocol.DLCode[I] = ResultCode then Success := True;
            if not Protocol.Success then Success := not Success;
            if not Success then
              if Upload then syslog('Upload error - log reports error "' + ResultCode + '".')
              else syslog('Download error - log reports error "' + ResultCode + '".');
          end;
        end;
        Close(Log);
      end;
    2:
      if Upload then syslog('Upload error - transfer log not found.')
      else syslog('Download error - transfer log not found.');
    else
      if Upload then syslog('Upload error - transfer log could not be opened.')
      else syslog('Download error - transfer log not found.');
  end;
end;

{$I-}
{$I+}
procedure PrepareUpload(var Passed, Converted: Boolean; var ConversionTime: LongInt;
  var Entry: FBRec; var Description: FileDescription);
var
  UploadFile: File;
  Stamp, Started, Ended: LongInt;
  Name, ReservedName, Specs, Kind: astr;
  DosStamp: DateTime;
  FileStamp: DateTimeRec;
  ReservedWords: array[1..3] of Word;
  Width, Height, Colors: Word;
  OldArchive, NewArchive: Integer;
begin
  Entry.FileName := align(Entry.FileName);
  clearparams;
  setparam(1, Entry.FileName);
  ConversionTime := 0;
  Converted := False;
  Passed := True;
  Assign(UploadFile, CurrentFileArea.Path + sqoutsp(Entry.FileName));
  OpenFile(UploadFile, $42, 1);
  if IOResult = 0 then
  begin
    Entry.Size := FileSize(UploadFile);
    GetFTime(UploadFile, Stamp);
    UnpackTime(Stamp, DosStamp);
    Move(DosStamp, FileStamp, SizeOf(DosStamp));
    Entry.FileDate := COMMON.dt2unix(FileStamp);
    Close(UploadFile);
  end
  else
  begin
    Passed := False;
    Entry.Size := 0;
    Entry.FileDate := 0;
    Entry.FileStatus := Entry.FileStatus + [Offline];
    lprintn($2AC);
    syslog('Upload "' + Entry.FileName + '" missing from directory.');
  end;
  Name := sqoutsp(Entry.FileName);
  OldArchive := arctype(Copy(Entry.FileName, 10, 3));
  loadarc(OldArchive);
  Entry.FileStatus := Entry.FileStatus + [Available];
  if Passed then
    case Config.FileTest of
      1:
        if Common.Archive.Test <> '' then
          arcintegritytest(Passed, OldArchive, CurrentFileArea.Path + Name);
      2:
        if Config.VirusScanner <> '' then
        begin
          lpromptn($2A9);
          virusscan(Passed, CurrentFileArea.Path + Name);
          checktestinfo(Entry, Description, Passed);
          setparam(1, Entry.FileName);
          if Passed then
          begin
            Name := sqoutsp(Entry.FileName);
            OldArchive := arctype(Copy(Entry.FileName, 10, 3));
            lprintn($2AA);
          end
          else
          begin
            lprintn($2AB);
            syslog('Upload "' + Name + '" failed virus scan.');
            Entry.FileStatus := Entry.FileStatus - [Available];
          end;
        end;
    end;
  NewArchive := arctype(CurrentFileArea.ArcType);
  if NewArchive = 0 then NewArchive := OldArchive;
  if Passed and (OldArchive <> 0) then
  begin
    Converted := False;
    if (OldArchive <> NewArchive) and (NewArchive > 0) then
    begin
      Converted := True;
      if cso then Converted := pynq(LangStr($2AD), True);
    end;
    if Converted then
    begin
      Started := COMMON.ltime;
      convertarc(Entry, Description, CurrentFileArea.ArcType, False, False, Passed);
      Ended := COMMON.ltime;
      ConversionTime := Ended - Started + ConversionTime;
      if not Passed then NewArchive := OldArchive;
    end;
    loadarc(NewArchive);
    if Common.Archive.Comment <> '' then
    begin
      Specs := sqoutsp(CurrentFileArea.Path + Entry.FileName);
      arccomment(Passed, NewArchive, Specs);
      Assign(UploadFile, CurrentFileArea.Path + sqoutsp(Entry.FileName));
      OpenFile(UploadFile, $42, 1);
      if IOResult = 0 then
      begin
        Entry.Size := FileSize(UploadFile);
        GetFTime(UploadFile, Stamp);
        UnpackTime(Stamp, DosStamp);
        Move(DosStamp, FileStamp, SizeOf(DosStamp));
        Entry.FileDate := COMMON.dt2unix(FileStamp);
        Close(UploadFile);
      end;
    end;
    if Config.ImportFileID and (Common.Archive.Decompress <> '') then
    begin
      lpromptn($2B3);
      getdiz(CurrentFileArea.Path, Entry, Description, Boolean(NewArchive), Passed);
    end;
    Passed := True;
  end;
  if (fbUseGIFSpecs in CurrentFileArea.FStatus) and isgifext(Entry.FileName) then
  begin
    getgifspecs(sqoutsp(CurrentFileArea.Path + Entry.FileName), Width, Height, Colors, Kind);
    Specs := cstrl(Width) + 'x' + cstrl(Height) + ',' +
      cstrl(Colors) + 'c,' + Kind;
    if Kind <> 'NOTGIF' then addgifdesc(Specs, Entry, Description);
  end;
  Entry.FileName := align(Entry.FileName);
  initdesc(Entry, Description);
  Entry.ULDate := COMMON.ltime;
  Entry.Uploader := ThisUser.Name;
  Entry.FilePoints := filepoints(Entry.Size, Config.ULFPForFile);
  if Passed then
    if aacs(Config.ULValReq) then Entry.FileStatus := Entry.FileStatus + [Validated];
end;
{$I-}

{$I+}
procedure ProcessBatchUploads(Elapsed: LongInt; ProtocolKey: Char; LogName: String);
type
  ConsoleSpeed = String[6];
var
  LocalBaud: ConsoleSpeed absolute spd;
  Count, Bytes, CPS, ReservedTime, Points, Accepted, AcceptedBytes, ConversionTime, Refund: LongInt;
  Search: SearchRec;
  NoSpace, Disconnected, Converted, Passed, KeepFile: Boolean;
  Name: String[15];
  ErrorText: String[25];
  I, QueueIndex, Area: Integer;
  Entry: FBRec;
  Description: FileDescription;
  SavedArea: Integer;
begin
  inbank := True;
  Refund := Round(Elapsed * (Config.ULRefund / 100));
  FreeTime := FreeTime + Refund;
  SavedArea := CurrentFileAreaNum;
  ConversionTime := 0;
  Converted := False;
  KeepFile := True;
  Disconnected := False;
  lil := 0;
  lprintn($2B9);
  Count := 0;
  Bytes := 0;
  Accepted := 0;
  AcceptedBytes := 0;
  Points := 0;
  FindFirst(ConfigDir + '\FILE\*.*', Dos.Archive, Search);
  while DosError = 0 do
  begin
    Inc(Count);
    Inc(Bytes, Search.Size);
    FindNext(Search);
  end;
  if Count = 0 then
  begin
    lprintn($2BA);
    inbank := False;
    Exit;
  end;
  nl;
  if Elapsed = 0 then CPS := 0
  else CPS := Bytes div Elapsed;
  lprint(LangStr($2C7) + cstrl(Count) + ' ' +
    aonoff(Count = 1, LangStr($5A), LangStr($5B)));
  lprint(LangStr($2C9) + cstrl(Bytes) + ' ' +
    aonoff(Bytes = 1, LangStr($56), LangStr($57)));
  lprint(LangStr($2CA) + COMMON.ctime(Elapsed));
  lprint(LangStr($2CB) + cstrl(CPS) + LangStr($2CC));
  FindFirst(ConfigDir + '\FILE\*.*', Dos.Archive, Search);
  clearparams;
  while DosError = 0 do
  begin
    ErrorText := '';
    Name := align(Search.Name);
    FillChar(Entry, SizeOf(FBRec), 0);
    Entry.FileName := Name;
    Entry.Size := Search.Size;
    QueueIndex := -1;
    KeepFile := True;
    setparam(1, Name);
    if LogName <> '' then checkdszlog(True, LogName, Name, ProtocolKey, Passed)
    else Passed := True;
    lprintn($2B7);
    if Passed then
    begin
      QueueIndex := batchindex(True, Name);
      if QueueIndex = -1 then
      begin
        lprintn($2B6);
        Passed := canupload(Name);
        if Passed then
        begin
          Entry.Extended := -1;
          for I := 1 to 5 do
          begin
            FillChar(Description[I].Text, 257, 0);
            Description[I].Disk.NextLink := -1;
            Description[I].NextLink := -1;
          end;
          if not Disconnected then fileinfo(Entry, Description, False);
          if HangUp or Disconnected then
          begin
            LocalBaud := 'KB';
            if not Disconnected then
            begin
              Disconnected := HangUp;
              pausemode := 0;
              lprint('Disconnected after transfer - processing files locally');
              syslog('Hungup after transfer - processing files locally');
            end;
            HangUp := False;
            Entry.Description := '/** Not in upload queue - hungup after transfer **';
            Entry.Extended := -1;
            for I := 1 to 5 do
            begin
              FillChar(Description[I].Text, 257, 0);
              Description[I].Disk.NextLink := -1;
              Description[I].NextLink := -1;
            end;
          end;
          Area := FindAreaIdx(Config.ULBase, False, False);
          if (Area = -1) and (Config.ULBase <> '') then
            sl1('Default upload base "' + Config.ULBase + '" is missing!');
          if Entry.Description[1] = '/' then
          begin
            Area := -1;
            Entry.Description := Copy(Entry.Description, 2, 255);
          end;
          ymbadd(True, Entry.Description, Name, CurrentFileArea.Path,
            QueueDescription(Description), Area, 0, 0, 0, False, False, False);
          QueueIndex := batchindex(True, Name);
        end
        else ErrorText := 'Illegal filename';
      end;
    end;
    if Passed and (QueueIndex > -1) then
    begin
      if UploadQueue^[QueueIndex].FileArea = -1 then
        UploadQueue^[QueueIndex].FileArea := FindAreaIdx(Config.SysOpULBase, False, False);
      if UploadQueue^[QueueIndex].FileArea = -1 then
      begin
        ErrorText := 'bad SysOp upload area';
        Passed := False;
        KeepFile := False;
      end;
      FillChar(Entry, SizeOf(FBRec), 0);
      Entry.Description := UploadQueue^[QueueIndex].Desc;
      Entry.FileName := UploadQueue^[QueueIndex].FileName;
      Entry.Extended := -1;
      Entry.PasswordCRC := UploadQueue^[QueueIndex].FilePW;
      loadbatchdesc(True, UploadQueue^[QueueIndex], QueueDescription(Description));
    end
    else
    begin
      Passed := False;
      KeepFile := False;
    end;
    if Passed then
    begin
      fiscan(UploadQueue^[QueueIndex].FileArea);
      lprintn($2BB);
      MoveFile(Passed, NoSpace, True, sqoutsp(ConfigDir + '\FILE\' + Name),
        sqoutsp(CurrentFileArea.Path + Name));
      if not Passed then
      begin
        lprintn($2BD);
        if NoSpace then ErrorText := 'error moving file (no space)'
        else ErrorText := 'error moving file';
        KeepFile := False;
      end;
    end;
    if Passed then PrepareUpload(Passed, Converted, ConversionTime, Entry, Description);
    if not KeepFile then
    begin
      kill(ConfigDir + '\' + sqoutsp(Name));
      syslog('Errors uploading "' + sqoutsp(Name) + '"' +
        aonoff(ErrorText <> '', ' - ' + ErrorText, ''));
      lprintn($2BC);
      if Bytes <> 0 then
      begin
        Refund := Refund - Round((Entry.Size div Bytes * Elapsed) * (Config.ULRefund / 100));
        FreeTime := FreeTime - Round((Entry.Size div Bytes * Elapsed) * (Config.ULRefund / 100));
      end;
    end
    else
    begin
      batchdelete(True, QueueIndex);
      savefdesc(Entry, Description);
      OpenFile(FileBase, $41, SizeOf(FBRec));
      Seek(FileBase, FileSize(FileBase));
      Write(FileBase, Entry);
      Close(FileBase);
      AddFileIdx(Entry.FileName, CurrentFileAreaNum);
      if Passed then
      begin
        syslog('Upload ' + sqoutsp(Name) + ' to `0E' + CurrentFileArea.Desc + '`07');
        Inc(Accepted);
        Inc(AcceptedBytes, Entry.Size);
        Inc(Points, filepoints(Entry.Size, Config.ULFPForUser));
      end
      else syslog('Rejected ' + sqoutsp(Name) + ' (saved: `0E' + CurrentFileArea.Desc + '`07)');
      if Config.DLCheckType <> 2 then Points := 0;
    end;
    FindNext(Search);
  end;
  lprintn($2D4);
  lprint(LangStr($2C7) + cstrl(Accepted) + ' ' +
    aonoff(Accepted = 1, LangStr($5A), LangStr($5B)));
  if Count - Accepted > 0 then lprint(LangStr($2C8) +
    cstrl(Count - Accepted) + ' ' + aonoff(Count - Accepted = 1, LangStr($5A), LangStr($5B)));
  if Accepted > 0 then
  begin
    lprint(LangStr($2C9) + FormatNumber(AcceptedBytes, 0) + ' ' +
      aonoff(AcceptedBytes = 1, LangStr($56), LangStr($57)));
    if Points <> 0 then lprint(LangStr($2CD) + FormatNumber(Points, 0) + ' ' +
      aonoff(Points = 1, LangStr($58), LangStr($59)));
    lprint(LangStr($2CA) + COMMON.ctime(Elapsed));
    if Converted then lprint(LangStr($2CE) + COMMON.ctime(ConversionTime) + LangStr($2CF));
    lprint(LangStr($2D0) + COMMON.ctime(Refund) + ' (' + cstrl(Config.ULRefund) + '%)');
  end;
  if Accepted > 0 then
  begin
    lprintn($2D1);
    inchistory(24, Accepted);
    inchistory(26, AcceptedBytes div 1024);
    if aacs(Config.ULValReq) then
    begin
      lprintn($2D3);
      Inc(ThisUser.Uploads, Accepted);
      Inc(ThisUser.FilePoints, Points);
      Inc(ThisUser.UK, AcceptedBytes div 1024);
    end
    else lprintn($2D2);
  end;
  if Common.choptime <> 0.0 then
  begin
    Common.choptime := Common.choptime + Refund;
    FreeTime := FreeTime - Refund;
    lprintn($2BF);
    lprintn($2C0);
  end;
  inbank := False;
  HangUp := Disconnected;
  loadfileboard(SavedArea);
end;
{$I-}

function ExpandProtocolCommand(Command, Name: String; ProtocolKey: Char): String;
var
  Pass: Integer;

  procedure ExpandTokens;
  var
    I, CommandLength: Integer;
    C: Char;
    Reserved: Byte;
    Output: String;
  begin
    Output := '';
    CommandLength := Length(Command);
    for I := 1 to CommandLength do
    begin
      C := Command[I];
      if (C = '~') and (I < CommandLength - 1) then
      begin
        case Command[I + 1] of
          'P':
            case Command[I + 2] of
              'T': Output := Output + ConfigDir;
              'L': Output := Output + Protocol.TempLog;
              'F': Output := Output + Name;
              else Output := Output + '~' + Command[I + 1] + Command[I + 2];
            end;
          else Output := Output + '~' + Command[I + 1] + Command[I + 2];
        end;
        Inc(I, 2);
      end
      else Output := Output + C;
    end;
    Command := Output;
  end;

begin
  LoadProtocol(ProtocolKey);
  if Pos('~', Command) > 0 then
    for Pass := 1 to 2 do ExpandTokens;
  ExpandProtocolCommand := mci(Command);
end;

function CanDownloadQueue: Boolean;
begin
  CanDownloadQueue := True;
  if not (fNoDLTime in ThisUser.AC) then
    if batchtime(False) > nsl then
    begin
      lprintn($279);
      lprintn($27A);
      CanDownloadQueue := False;
    end;
end;

{$I+}
procedure RunDownloadProtocol(FileName: String; ProtocolKey: Char;
  var Started, Finished: LongInt; var ErrorLevel: Integer);
var
  Reserved: Integer;
  Banner: String[79];
  Commands: Text;
begin
  LoadProtocol(ProtocolKey);
  Started := COMMON.ltime;
  if RemoteSession then
  begin
    update_nodestatus(NodeNumber, LangStr($771));
    Assign(Commands, doorbatch);
    Rewrite(Commands);
    WriteLn(Commands, 'ECHO OFF');
    if Protocol.EnvCmd <> '' then
      WriteLn(Commands, ExpandProtocolCommand(Protocol.EnvCmd, '', ProtocolKey));
    WriteLn(Commands, Config.ProtPath + ExpandProtocolCommand(Protocol.DLCmd, FileName, ProtocolKey));
    WriteLn(Commands, 'EXIT');
    Close(Commands);
    if useron then Banner := 'Sending file(s) to ' + ThisUser.Name + '!'
    else Banner := 'Sending file(s) . . .';
    Banner := mln(Banner, $37) + COMMON.etime(COMMON.ltime);
    shelldos(False, Config.SwapOnXfer, doorbatch, '', Banner, ErrorLevel);
    kill(doorbatch);
    update_nodestatus(NodeNumber, LangStr($76D));
  end;
  Finished := COMMON.ltime;
end;

{$I+}
procedure execbatch(var Success: Boolean; FileName: String;
  ProtocolKey: Char; var Started, Finished: LongInt);
var
  Reserved: Integer;
  Banner: String[79];
  Commands: Text;
  ErrorLevel: Integer;
begin
  LoadProtocol(ProtocolKey);
  Started := COMMON.ltime;
  if RemoteSession then
  begin
    update_nodestatus(NodeNumber, LangStr($771));
    Assign(Commands, doorbatch);
    Rewrite(Commands);
    WriteLn(Commands, 'ECHO OFF');
    if Protocol.EnvCmd <> '' then
      WriteLn(Commands, ExpandProtocolCommand(Protocol.EnvCmd, '', ProtocolKey));
    WriteLn(Commands, Config.ProtPath + ExpandProtocolCommand(Protocol.ULCmd, FileName, ProtocolKey));
    WriteLn(Commands, 'EXIT');
    Close(Commands);
    if useron then Banner := 'Receiving file(s) from ' + ThisUser.Name + '!'
    else Banner := 'Receiving file(s) . . .';
    Banner := mln(Banner, $37) + COMMON.etime(COMMON.ltime);
    shelldos(False, Config.SwapOnXfer, doorbatch, ConfigDir + '\FILE', Banner, ErrorLevel);
    if Protocol.Batch then Success := True
    else
    begin
      Success := ErrorLevel = value(Protocol.DLCode[1]);
      if not Protocol.Success then Success := not Success;
    end;
    kill(doorbatch);
    update_nodestatus(NodeNumber, LangStr($76D));
  end;
  Finished := COMMON.ltime;
end;

{$I-}
procedure selectprotocol(Download: Boolean; var ProtocolKey: Char);
var
  Reserved: LongInt;
  Keys: String;
begin
  LoadProtocol(ProtocolKey);
  if (((ProtocolKey = '!') or
       ((Download and (Protocol.ULCmd = '')) or
        ((not Download) and (Protocol.DLCmd = '')))) or
      (Protocol.Desc = '')) or (not Protocol.Active) then
    repeat
      ShowProtocols(Download, False, Keys);
      lpromptn($278);
      onek(ProtocolKey, Keys + '?' + #13);
      if ProtocolKey = #13 then ProtocolKey := '!';
      if ProtocolKey = '?' then printf('PROTHELP');
    until (ProtocolKey <> '?') or HangUp;
  TransferProtocol := ProtocolKey;
end;

{$I+}
procedure UpdateDownloadRecord(Area: LongInt; Name: String);
var
  SavedArea: LongInt;
  Entry: FBRec;
  Index: LongInt;
begin
  if (Area < 0) or (Area > maxulb) then Exit;
  SavedArea := CurrentFileAreaNum;
  fiscan(Area);
  Name := align(Name);
  Index := 0;
  OpenFile(FileBase, $42, SizeOf(FBRec));
  while not EOF(FileBase) do
  begin
    Seek(FileBase, Index);
    Read(FileBase, Entry);
    if Entry.FileName = Name then
    begin
      Inc(Entry.Downloads);
      Entry.DLDate := COMMON.ltime;
      Seek(FileBase, Index);
      Write(FileBase, Entry);
      Break;
    end;
    Inc(Index);
  end;
  Close(FileBase);
  loadboard(SavedArea);
end;

{$I-}
procedure PrepareDownload(CDROM: Boolean; Path, Name: String;
  var Source: String; var Finished: Boolean);
var
  NoSpace: Boolean;
begin
  clearparams;
  setparam(1, Name);
  Finished := True;
  if CDROM then
  begin
    lprintn($27B);
    CopyFile(Finished, NoSpace, True, Path + Name, ConfigDir + '\' + Name);
    if NoSpace then lprintn($27D);
    Source := ConfigDir + '\' + Name;
  end
  else Source := Path + Name;
end;

{$I+}
procedure RunDownloadQueue(ProtocolKey: Char);
var
  Entry: QueueRec;
  BeepAfter, NoSpace, IncludeDescriptions, Success: Boolean;
  WaitTime, ErrorLevel, LineNumber, SecondsLeft, I: Integer;
  TransferList, DescriptionList: Text;
  Line: String[50];
  Name, LogName, TransferName: astr;
  SumCPS, CPS, Started, Finished: LongInt;
  Count, ChargedCount, Bytes, ChargedBytes, Points, ChargedPoints: LongInt;
  Key: Char;
  Description: FileDescription;

  procedure RecordDownload;
  begin
    UpdateDownloadRecord(Entry.FileArea, Entry.FileName);
    Inc(Count);
    Inc(Bytes, Entry.FileSize);
    Inc(Points, Entry.Points);
    if not Entry.FreeRatio then
    begin
      Inc(ChargedCount);
      Inc(ChargedBytes, Entry.FileSize);
      Inc(ChargedPoints, Entry.Points);
    end;
    batchdelete(False, I);
  end;

begin
  Key := ' ';
  Started := COMMON.ltime;
  Finished := COMMON.ltime;
  SumCPS := 0;
  CPS := 0;
  ChargedPoints := 0;
  Points := 0;
  Bytes := 0;
  ChargedBytes := 0;
  ChargedCount := 0;
  Count := 0;
  BeepAfter := False;
  if spd = 'KB' then
  begin
    NodelistInputHelp := LangStr($448);
    inputpath(LangStr($28F), LocalDownloadPath, 75, True);
    if LocalDownloadPath = '' then Exit;
    nl;
    syslog('Download path ' + LocalDownloadPath);
    Protocol.Batch := True;
  end
  else
  begin
    selectprotocol(False, ProtocolKey);
    if ProtocolKey = '!' then Exit;
    LoadProtocol(ProtocolKey);
  end;
  if Protocol.Batch then
  begin
    Assign(TransferList, ConfigDir + '\XF.LST');
    Rewrite(TransferList);
    TransferName := Protocol.FList + ConfigDir + '\XF.LST';
    LogName := ExpandProtocolCommand(Protocol.TempLog, '', ProtocolKey);
    kill(LogName);
    purgedir(ConfigDir + '\FILE\', '*.*');
    IncludeDescriptions := False;
    if Config.AllowDLDesc then IncludeDescriptions := pynq(LangStr($27E), True);
    BeepAfter := pynq(LangStr($27F), False);
    if IncludeDescriptions then
    begin
      if spd = 'KB' then Assign(DescriptionList, LocalDownloadPath + 'FILES.1')
      else Assign(DescriptionList, ConfigDir + '\FILES.1');
      Rewrite(DescriptionList);
    end;
    for I := 1 to DownloadCount do
    begin
      if HangUp then Break;
      Entry := DownloadQueue^[I];
      Name := sqoutsp(Entry.FileName);
      if spd = 'KB' then Success := True
      else PrepareDownload(Entry.ReadOnly, Entry.Path, Name, TransferName, Success);
      if Success then
      begin
        if IncludeDescriptions then
        begin
          loadbatchdesc(False, Entry, QueueDescription(Description));
          WriteLn(DescriptionList, Entry.FileName + '  ' + Entry.Desc);
          LineNumber := 2;
          repeat
            Line := Description[(LineNumber - 1) div 5 + 1].Lines[(LineNumber - 1) mod 5 + 1];
            if Line <> '' then WriteLn(DescriptionList, '              ' + Line);
            Inc(LineNumber);
          until (Line = '') or (LineNumber > 25);
        end;
        WriteLn(TransferList, TransferName);
      end;
    end;
    Success := True;
    if IncludeDescriptions then
    begin
      WriteLn(TransferList, ConfigDir + '\FILES.1');
      Close(DescriptionList);
    end;
    Close(TransferList);
    if spd <> 'KB' then
    begin
      lprintn($280);
      RunDownloadProtocol(Protocol.FList + ConfigDir + '\XF.LST', ProtocolKey, Started, Finished, ErrorLevel);
    end
    else
    begin
      Started := COMMON.ltime;
      nl;
    end;
    I := 1;
    while I <= DownloadCount do
    begin
      Success := True;
      Entry := DownloadQueue^[I];
      Name := sqoutsp(Entry.FileName);
      if Entry.ReadOnly and (spd <> 'KB') then
      begin
        TransferName := ConfigDir + '\' + Name;
        kill(TransferName);
      end
      else TransferName := Entry.Path + Name;
      if spd = 'KB' then
      begin
        sprompt('`07' + mln(Name, 13));
        CopyFile(Success, NoSpace, True, TransferName, LocalDownloadPath + Name);
      end
      else checkdszlog(False, LogName, TransferName, ProtocolKey, Success);
      if Success then
      begin
        syslog(aonoff(spd = 'KB', 'Local', 'Batch') + ' download "' + Name +
          '" (' + FormatNumber(Entry.FileSize, 0) + ' bytes' +
          aonoff(Entry.FreeRatio or (Config.DLCheckType <> 2), '',
            ', ' + cstrl(Entry.Points) + ' points') + ')');
        RecordDownload;
      end
      else Inc(I);
    end;
    if spd = 'KB' then Finished := COMMON.ltime;
    if Finished <> Started then CPS := Bytes div (Finished - Started)
    else CPS := Bytes;
    syslog(aonoff(spd = 'KB', 'Local', 'Batch') + ' download totals: ' +
      cstrl(Count) + ' files, ' + FormatNumber(Bytes, 0) + ' bytes (' +
      cstrl(CPS) + ' cps)' + aonoff((ChargedPoints > 0) and
        (Config.DLCheckType = 2), ', ' + cstrl(ChargedPoints) + 'points', '') + '.');
    if Protocol.Bidirec and (spd <> 'KB') then
      ProcessBatchUploads(Finished - Started, ProtocolKey, LogName);
    kill(LogName);
    kill(ConfigDir + '\XF.LST');
    kill(ConfigDir + '\FILES.1');
  end
  else
  begin
    printf('NBATCHDL');
    if PrintfOk then
    begin
      lprintn($276);
      lprintn($277);
    end;
    pausescr;
    I := 1;
    while I <= DownloadCount do
    begin
      Entry := DownloadQueue^[I];
      if HangUp then Break;
      Name := sqoutsp(Entry.FileName);
      clearparams;
      setparam(1, Name);
      Success := False;
      lpromptn($282);
      onek(Key, LangStr($283) + #13);
      if LangChar($283, 1) = Key then Break
      else if LangChar($283, 2) = Key then Inc(I)
      else if Key = #13 then Success := True;
      if Success then PrepareDownload(Entry.ReadOnly, Entry.Path, Name, TransferName, Success);
      if Success then
      begin
        lprintn($280);
        RunDownloadProtocol(TransferName, ProtocolKey, Started, Finished, ErrorLevel);
        Success := ErrorLevel = value(Protocol.DLCode[1]);
        if not Protocol.Success then Success := not Success;
        if Entry.ReadOnly then kill(TransferName);
        if not Success then
        begin
          lprintn($281);
          syslog('Unsuccessful download "' + Name + '".');
        end
        else
        begin
          if Finished <> Started then CPS := Entry.FileSize div (Finished - Started)
          else CPS := Entry.FileSize;
          Inc(SumCPS, CPS);
          syslog('Download "' + Name + '" (' + FormatNumber(Entry.FileSize, 0) +
            ' bytes, ' + cstrl(CPS) + ' cps' +
            aonoff(Entry.FreeRatio or (Config.DLCheckType <> 2), '',
              ', ' + cstrl(Entry.Points) + ' points') + ')');
          RecordDownload;
        end;
      end;
    end;
    if Count <> 0 then CPS := SumCPS div Count
    else CPS := 0;
  end;
  if DownloadCount = 0 then
  begin
    kill(ConfigDir + '\DOWNLOAD.QQD');
    kill(ConfigDir + '\DOWNLOAD.QQQ');
  end;
  lprintn($2D4);
  lprint(LangStr($2C7) + cstrl(Count) + ' ' +
    aonoff(Count = 1, LangStr($5A), LangStr($5B)));
  if Count > 0 then
  begin
    lprint(LangStr($2C9) + FormatNumber(Bytes, 0) + ' ' +
      aonoff(Bytes = 1, LangStr($56), LangStr($57)));
    if Points <> 0 then lprint(LangStr($2CD) + FormatNumber(Points, 0) + ' ' +
      aonoff(Points = 1, LangStr($58), LangStr($59)));
  end;
  lprint(LangStr($2CA) + COMMON.ctime(Finished - Started));
  lprint(LangStr($2CB) + cstrl(CPS) + LangStr($2CC));
  Inc(ThisUser.TodayDL, ChargedCount);
  Inc(ThisUser.TodayDK, ChargedBytes div 1024);
  Inc(ThisUser.Downloads, ChargedCount);
  Inc(ThisUser.DK, ChargedBytes div 1024);
  if Config.DLCheckType = 2 then Dec(ThisUser.FilePoints, ChargedPoints);
  if Count <> 0 then inchistory(25, Count);
  if Bytes <> 0 then inchistory(27, Bytes div 1024);
  listbatchfiles(False);
  if BeepAfter then
  begin
    if numbatchfiles(False) = 0 then WaitTime := 10
    else WaitTime := 30;
    Count := COMMON.ltime;
    lprompt(LangStr($285) + mn(WaitTime, 2));
    ProtocolKey := #0;
    LineNumber := WaitTime + 1;
    repeat
      SecondsLeft := WaitTime - (COMMON.ltime - Count);
      if SecondsLeft <> LineNumber then
      begin
        sprompt(#8#8 + mn(SecondsLeft, 2));
        LineNumber := SecondsLeft;
      end;
      if not ScriptInputIdle then getkey(ProtocolKey);
      ProtocolKey := UpCase(ProtocolKey);
      if LangChar($286, 1) <> ProtocolKey then
        if (LangChar($286, 2) = ProtocolKey) or (COMMON.ltime - Count >= WaitTime) then
        begin
          next := False;
          HangUp := True;
        end;
    until (LangChar($286, 1) = ProtocolKey) or HangUp;
  end;
end;

{$I+}
procedure send1(Path, Name: String; Size, Points: LongInt;
  Listed, CDROM: Boolean; Protocol: Char; var Finished: Boolean);
var
  Started, Ended, CPS: LongInt;
  ErrorLevel, ReservedWord: Integer;
  ListFile: Text;
  TransferName, LogName: astr;
  ReservedByte: Byte;
  NoSpace: Boolean;
begin
  if spd = 'KB' then
  begin
    NodelistInputHelp := LangStr($448);
    inputpath(LangStr($28F), LocalDownloadPath, 75, True);
    if LocalDownloadPath = '' then Exit;
    nl;
    syslog('Download path ' + LocalDownloadPath);
    Started := COMMON.ltime;
    CopyFile(Finished, NoSpace, True, Path + Name, LocalDownloadPath + Name);
    Ended := COMMON.ltime;
    Common.Protocol.Batch := True;
  end
  else
  begin
    selectprotocol(False, Protocol);
    if Protocol = '!' then Exit;
    Finished := True;
    PrepareDownload(CDROM, Path, Name, TransferName, Finished);
    LoadProtocol(Protocol);
  end;
  if Common.Protocol.Batch then
  begin
    Assign(ListFile, ConfigDir + '\XF.LST');
    Rewrite(ListFile);
    WriteLn(ListFile, TransferName);
    Close(ListFile);
    TransferName := Common.Protocol.FList + ConfigDir + '\XF.LST';
    LogName := ExpandProtocolCommand(Common.Protocol.TempLog, '', Protocol);
    kill(LogName);
  end;
  if (spd = 'KB') or Finished then
  begin
    if spd <> 'KB' then
    begin
      lprintn($280);
      RunDownloadProtocol(TransferName, Protocol, Started, Ended, ErrorLevel);
      if Common.Protocol.Batch then
        checkdszlog(False, LogName, Path + Name, Protocol, Finished)
      else
      begin
        Finished := ErrorLevel = value(Common.Protocol.DLCode[1]);
        if not Common.Protocol.Success then Finished := not Finished;
      end;
      if CDROM then kill(ConfigDir + '\' + Name);
    end;
    if Finished then
    begin
      if not Listed then
      begin
        Inc(ThisUser.Downloads);
        Inc(ThisUser.TodayDK, Size div 1024);
        Inc(ThisUser.TodayDL);
        Inc(ThisUser.DK, Size div 1024);
        if Config.DLCheckType = 2 then Dec(ThisUser.FilePoints, Points);
      end;
      inchistory(25, 1);
      inchistory(27, Size div 1024);
      if Ended <> Started then CPS := Size div (Ended - Started)
      else CPS := Size;
      syslog(aonoff(spd = 'KB', 'Local d', 'D') + 'ownload "' + Name +
        '" (' + FormatNumber(Size, 0) + ' bytes, ' + cstrl(CPS) + ' cps)');
      lprint(LangStr($287) + cstrl(CPS) + LangStr($288));
      lprint(LangStr($28A) + Name + aonoff(Listed, LangStr($289), ''));
      lprint(LangStr($2C9) + FormatNumber(Size, 0) + ' ' +
        aonoff(Size = 1, LangStr($56), LangStr($57)));
      if Points <> 0 then lprint(LangStr($2CD) + cstrl(Points) + ' ' +
        aonoff(Points = 1, LangStr($58), LangStr($59)));
      lprint(LangStr($2CA) + COMMON.ctime(Ended - Started));
      if Common.Protocol.Batch then
      begin
        if Common.Protocol.Bidirec and (spd <> 'KB') then
          ProcessBatchUploads(Ended - Started, Protocol, LogName);
        kill(LogName);
        kill(ConfigDir + '\XF.LST');
      end;
    end;
  end;
  if not Finished then
  begin
    lprintn($281);
    syslog('Unsuccessful download "' + sqoutsp(Name) + '".');
  end;
  nl;
end;
{$I-}

procedure RunUploadQueue(ProtocolKey: Char);
var
  QueueEntry: QueueRec;
  BeepAfter, ReservedFlag, Success: Boolean;
  ReservedBytes: array[1..7] of Byte;
  I: Integer;
  ReservedName: String;
  Name, LogName, ReceiveDir: astr;
  ReservedTime, Started, Finished: LongInt;
  ReservedKeys: array[1..24] of Byte;
  Key: Char;

  procedure ClearReceiveDir;
  begin
    lprintn($280);
    purgedir(ConfigDir + '\FILE\', '*.*');
  end;

begin
  selectprotocol(False, ProtocolKey);
  if ProtocolKey = '!' then Exit;
  Success := True;
  Key := ' ';
  LoadProtocol(ProtocolKey);
  if Protocol.Batch then
  begin
    ReceiveDir := ConfigDir + '\FILE\';
    LogName := ExpandProtocolCommand(Protocol.TempLog, '', ProtocolKey);
    kill(LogName);
    printf('BATCHUL');
    nl;
    BeepAfter := pynq(LangStr($2C6), True);
    ClearReceiveDir;
    execbatch(Success, '', ProtocolKey, Started, Finished);
    if BeepAfter then pr1(#7#7#7#7#7#7#7#7#7#7);
    ProcessBatchUploads(Finished - Started, ProtocolKey, LogName);
  end
  else
  begin
    printf('NBATCHUL');
    if PrintfOk then
    begin
      lprintn($2C4);
      lprintn($2C5);
    end;
    pausescr;
    clearparams;
    for I := 1 to UploadCount do
    begin
      if HangUp then Break;
      QueueEntry := UploadQueue^[I];
      Name := sqoutsp(QueueEntry.FileName);
      setparam(1, Name);
      Success := False;
      lpromptn($2C1);
      onek(Key, LangStr($2C2) + #13);
      if LangChar($2C2, 1) = Key then Break
      else if Key = #13 then Success := True;
      ReceiveDir := ConfigDir + '\FILE\' + Name;
      if Success then
      begin
        ClearReceiveDir;
        execbatch(Success, ReceiveDir, ProtocolKey, Started, Finished);
        if not Success then
        begin
          lprintn($2BE);
          syslog('Unsuccessful upload "' + sqoutsp(Name) + '".');
        end
        else ProcessBatchUploads(Finished - Started, ProtocolKey, '');
      end;
    end;
  end;
end;

procedure filepassword(var Entry: FBRec; var Changed: Boolean);
var
  Password, Confirm: String[21];
begin
  Changed := pynq(LangStr($371), False);
  if Changed then
  begin
    Password := '';
    Confirm := '';
    inputmain(LangStr($372), Password, [' '..#254], Ord(LangChar($157, 1)), 20, 1, 0);
    if Password <> '' then
    begin
      inputmain(LangStr($373), Confirm, [' '..#254], Ord(LangChar($157, 1)), 20, 1, 0);
      if Confirm = Password then
      begin
        Entry.PasswordCRC := crc32str(Password);
        Changed := False;
      end
      else lprintn($374);
    end;
  end
  else Entry.PasswordCRC := 0;
end;

procedure ReadUploadDescription(var Name: String; var Entry: FBRec;
  var Description: FileDescription; var Area: Integer);
var
  I: Integer;
  Changed: Boolean;
begin
  Name := '';
  Area := -2;
  inputset(LangStr($2D5), Name, 12,
    ['!', '#'..'&', '(', ')', '-', '.', '0'..'9', '@'..'Z', '^', '_', '{', '}'..'~']);
  if Name <> '' then
  begin
    Name := align(Name);
    if canupload(Name) then
    begin
      FillChar(Entry, SizeOf(FBRec), 0);
      Entry.FileName := Name;
      Entry.Extended := -1;
      for I := 1 to 5 do
      begin
        FillChar(Description[I].Text, 257, 0);
        Description[I].Disk.NextLink := -1;
        Description[I].NextLink := -1;
      end;
      fileinfo(Entry, Description, False);
      if Entry.Description[1] = '/' then
      begin
        Area := -1;
        Entry.Description := Copy(Entry.Description, 2, 255);
      end
      else Area := CurrentFileAreaNum;
      if aacs(Config.FilePWACS) then
        repeat
          filepassword(Entry, Changed);
        until (not Changed) or HangUp;
    end;
  end;
end;

{$I+}
procedure iul(S: String);
var
  Name: String[15];
  Entry: FBRec;
  Description: FileDescription;
  Area, SavedArea, WantedArea, Queued: Integer;
  BlindUpload, Passed, Converted, First, StartTransfer, Reserved, Finished: Boolean;
  ConversionTime: LongInt;
  Choice: Char;
begin
  SavedArea := CurrentFileAreaNum;
  Finished := False;
  First := True;
  if S <> '' then
  begin
    WantedArea := value(S);
    changefileboard(WantedArea);
  end;
  if CurrentFileAreaNum <> WantedArea then loadfileboard(SavedArea);
  if (fbCDROM in CurrentFileArea.FStatus) and not so then
  begin
    lprintn($2D6);
    loadfileboard(SavedArea);
    abort := False;
    if Novice in ThisUser.Flags then pausescr;
    Exit;
  end;
  if not aacs(CurrentFileArea.ULACS) then
  begin
    lprintn($2D7);
    abort := False;
    if Novice in ThisUser.Flags then pausescr;
    loadfileboard(SavedArea);
    Exit;
  end;
  printf('upload');
  lprintn($29E);
  BlindUpload := False;
  if UploadCount = 0 then
  begin
    BlindUpload := aacs(Config.BlindULACS);
    if BlindUpload then BlindUpload := pynq(LangStr($2A4), False);
  end;
  repeat
    Queued := UploadCount;
    if (Queued > 0) or BlindUpload then
    begin
      if BlindUpload then StartTransfer := True
      else
      begin
        showbatch(True);
        StartTransfer := not pynq(LangStr($2D9), False);
      end;
      if StartTransfer then
        repeat
          Finished := True;
          listbatchfiles(True);
          lpromptn($2DA);
          onek(Choice, LangStr($2DB) + #13);
          if LangChar($2DB, 3) = Choice then
          begin
            removebatchfiles(True);
            Finished := False;
          end
          else if LangChar($2DB, 2) = Choice then
          begin
            cstuff(25, 2, False, ThisUser, CurrentUserNum);
            Finished := False;
          end
          else if (LangChar($2DB, 1) = Choice) or (Choice = #13) then
            RunUploadQueue(ThisUser.DefProtocol);
        until Finished or HangUp;
    end;
    if not Finished then
    begin
      nl;
      ReadUploadDescription(Name, Entry, Description, Area);
      if Area <> -2 then
      begin
        if spd = 'KB' then StartTransfer := True
        else if so then StartTransfer := pynq(LangStr($2DC), False)
        else StartTransfer := False;
        if StartTransfer then
        begin
          fiscan(Area);
          PrepareUpload(Passed, Converted, ConversionTime, Entry, Description);
          if not Passed then Passed := pynq(LangStr($2DD), True);
          if Passed then
          begin
            savefdesc(Entry, Description);
            OpenFile(FileBase, $41, SizeOf(FBRec));
            Seek(FileBase, FileSize(FileBase));
            Write(FileBase, Entry);
            Close(FileBase);
            AddFileIdx(Entry.FileName, CurrentFileAreaNum);
            syslog('Upload "' + Name + ' to `0E' + CurrentFileArea.Desc + '`07');
          end;
          Finished := True;
        end
        else ymbadd(True, Entry.Description, Entry.FileName, CurrentFileArea.Path,
          QueueDescription(Description), Area, 0, 0, 0, False, False, False);
      end;
    end;
    if (Name = '') and (Queued = 0) then Finished := True;
    First := False;
  until Finished or HangUp;
  loadfileboard(SavedArea);
end;
{$I-}

procedure batchdl;
var
  Choice: Char;
  Finished: Boolean;
begin
  repeat
    listbatchfiles(False);
    lpromptn($2DA);
    onek(Choice, LangStr($2DB) + #13);
    Finished := False;
    if LangChar($2DB, 3) = Choice then removebatchfiles(False)
    else if LangChar($2DB, 2) = Choice then
      cstuff(25, 2, False, ThisUser, CurrentUserNum)
    else if LangChar($2DB, 4) = Choice then Finished := True
    else if (LangChar($2DB, 1) = Choice) or (Choice = #13) then
      if CanDownloadQueue then
      begin
        RunDownloadQueue(ThisUser.DefProtocol);
        Finished := True;
      end;
  until Finished or HangUp;
end;

procedure BrowseDownload(Entry: FBRec; Description: FileDescription);
var
  Choice: Char;
  Finished: Boolean;
begin
  repeat
    Finished := True;
    nl;
    showfile(Entry, Description, False);
    nl;
    lpromptn($28B);
    onek(Choice, LangStr($28C) + #13);
    if LangChar($28C, 3) = Choice then
    begin
      if candownload(Entry, True) then
        addtoqueue(Entry, Description, CurrentFileArea.Path,
          fbNoRatio in CurrentFileArea.FStatus, fbCDROM in CurrentFileArea.FStatus, CurrentFileAreaNum);
    end
    else if (LangChar($28C, 1) = Choice) or (Choice = #13) then
    begin
      if candownload(Entry, True) then
      begin
        send1(CurrentFileArea.Path, sqoutsp(Entry.FileName), Entry.Size,
          Entry.FilePoints, (fbNoRatio in CurrentFileArea.FStatus) or (FreeDL in Entry.FileStatus),
          fbCDROM in CurrentFileArea.FStatus, ThisUser.DefProtocol, Finished);
        if Finished then UpdateDownloadRecord(CurrentFileAreaNum, Entry.FileName);
      end;
    end
    else if LangChar($28C, 2) = Choice then
    begin
      cstuff(25, 2, False, ThisUser, CurrentUserNum);
      Finished := False;
    end;
    nl;
  until Finished or HangUp;
end;

end.
