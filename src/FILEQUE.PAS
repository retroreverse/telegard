{ Batch transfer queue management. }
unit FILEQUE;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;


type
  QueueDescText = packed record
    Line: String[242];  { +0x00 Line in QueueDescText }
    NextOffset: LongInt;  { +0xF3 Next offset in QueueDescText }
    Reserved: array[1..10] of Byte;  { +0xF7 Reserved space in QueueDescText }
  end;
  QueueDescLine = packed record
    Offset: LongInt;  { +0x00 Offset in QueueDescLine }
    Data: QueueDescText;  { +0x04 Data in QueueDescLine }
  end;
  QueueDescription = array[1..5] of QueueDescLine;



function inbatch(Upload: Boolean; FileName: String): Boolean;
procedure ShowQueueFull(Upload: Boolean);
function batchindex(Upload: Boolean; FileName: String): Integer;
function numbatchfiles(Upload: Boolean): Integer;
function batchpoints(Upload: Boolean): LongInt;
function batchsize(Upload: Boolean): LongInt;
procedure showbatch(Upload: Boolean);
procedure listbatchfiles(Upload: Boolean);
procedure ShowQueue(Upload: Boolean);
procedure batchinfo;
procedure removebatchfiles(Upload: Boolean);
procedure clearbatch(Upload: Boolean);
procedure batchinsert(Upload: Boolean; Entry: QueueRec);
procedure ymbadd(Upload: Boolean; Desc, FileName, Path: String; Description: QueueDescription;
  Area: Integer; FileSize, Points, Password: LongInt;
  FreeRatio, FreeTime, ReadOnly: Boolean);
function batchtime(Upload: Boolean): LongInt;
procedure loadbatchdesc(Upload: Boolean; var Entry: QueueRec; var Description: QueueDescription);
procedure savebatchdesc(Upload: Boolean; var Entry: QueueRec; var Description: QueueDescription);
function RemoveQueueIndex(Upload: Boolean; Index: Integer): Boolean;
function RemoveQueueName(Upload: Boolean; FileName: String): Boolean;
procedure PromptQueueRemoval(Upload: Boolean);
procedure batchdelete(Upload: Boolean; EntryIndex: Byte);
procedure savebatch(Upload: Boolean);
procedure loadbatch(Upload: Boolean);

implementation

uses
  STRUTIL, Common3, FileUtil, ProtList, FileEdit;

{ Count files in the batch transfer queue. }
function numbatchfiles(Upload: Boolean): Integer;
begin
  if Upload then
    numbatchfiles := UploadCount
  else
    numbatchfiles := DownloadCount;
end;

{ Show queue full. }
procedure ShowQueueFull(Upload: Boolean);
begin
  if Upload then
    Common.lprintn(950)
  else
    Common.lprintn(951);
end;

{ Locate the entry in the batch queue. }
function batchindex(Upload: Boolean; FileName: String): Integer;
var
  Found, Index: Integer;  { Found and index for batchindex }
  Count: Byte;  { Count from numbatchfiles }
begin
  Found := -1;
  Count := numbatchfiles(Upload);
  for Index := 1 to Count do
  begin
    if (UploadQueue^[Index].FileName = FileName) and Upload then
      Found := Index;
    if (DownloadQueue^[Index].FileName = FileName) and not Upload then
      Found := Index;
    if Found <> -1 then Break;
  end;
  batchindex := Found;
end;

{ Check whether the file is already queued. }
function inbatch(Upload: Boolean; FileName: String): Boolean;
var
  Found: Boolean;  { Indicates a matching entry }
  Index: Integer;
  Count: Byte;  { Count from numbatchfiles }
begin
  Found := False;
  Count := numbatchfiles(Upload);
  for Index := 1 to Count do
  begin
    if (UploadQueue^[Index].FileName = FileName) and Upload then
      Found := True;
    if (DownloadQueue^[Index].FileName = FileName) and not Upload then
      Found := True;
    if Found then Break;
  end;
  inbatch := Found;
end;

{ Compute Total div 1024 for the caller. }
function batchsize(Upload: Boolean): LongInt;
var
  Total: LongInt;  { Total for batchsize }
  Index: Integer;
  Count: Byte;  { Count from numbatchfiles }
begin
  Total := 0;
  Count := numbatchfiles(Upload);
  for Index := 1 to Count do
  begin
    if Upload then
      if not UploadQueue^[Index].FreeRatio and not (fnodlratio in ThisUser.AC) then
        Inc(Total, UploadQueue^[Index].FileSize);
    if not Upload then
      if not DownloadQueue^[Index].FreeRatio and not (fnodlratio in ThisUser.AC) then
        Inc(Total, DownloadQueue^[Index].FileSize);
  end;
  batchsize := Total div 1024;
end;

{ Return Total. }
function batchpoints(Upload: Boolean): LongInt;
var
  Total: LongInt;  { Total for batchpoints }
  Index: Integer;
  Count: Byte;  { Count from numbatchfiles }
begin
  Total := 0;
  Count := numbatchfiles(Upload);
  for Index := 1 to Count do
  begin
    if Upload then
      if not UploadQueue^[Index].FreeRatio and not (fnodlratio in ThisUser.AC) then
        Inc(Total, UploadQueue^[Index].Points);
    if not Upload then
      if not DownloadQueue^[Index].FreeRatio and not (fnodlratio in ThisUser.AC) then
        Inc(Total, DownloadQueue^[Index].Points);
  end;
  batchpoints := Total;
end;

{ Return Total. }
function batchtime(Upload: Boolean): LongInt;
var
  Scale, Rate, Total: LongInt;  { Scale, rate and total for batchtime }
  Count: Byte;  { Count from numbatchfiles }
  Index: Integer;
begin
  Total := 0;
  Count := numbatchfiles(Upload);
  for Index := 1 to Count do
  begin
    if spd = 'KB' then Rate := Modem.WaitBaud div 10
    else Rate := value(spd) div 10;
    if TransferRateBoost then Rate := Rate + Rate div 10;
    if Upload then
      if not (UploadQueue^[Index].FreeTime or (fnodltime in ThisUser.AC)) then
        Inc(Total, UploadQueue^[Index].FileSize div Rate);
    if not Upload then
      if not (DownloadQueue^[Index].FreeTime or (fnodltime in ThisUser.AC)) then
        Inc(Total, DownloadQueue^[Index].FileSize div Rate);
  end;
  batchtime := Total;
end;

{ Show batch and update abort. }
procedure showbatch(Upload: Boolean);
var
  Entry: QueueRec;  { Working QueueRec record }
  Count: Byte;  { Count from numbatchfiles }
  Index: Integer;
  Rate, Seconds, TotalSize, TotalPoints, TotalTime: LongInt;  { Rate, seconds, total size, total points and total time for showbatch }
  ChargedSize, ChargedPoints, ChargedTime: LongInt;  { Charged size, charged points and charged time for showbatch }
begin
  Common.nl;
  abort := False;
  Count := numbatchfiles(Upload);
  if Count = 0 then ShowQueueFull(Upload)
  else
  begin
    TotalSize := 0;
    TotalPoints := 0;
    TotalTime := 0;
    ChargedSize := 0;
    ChargedPoints := 0;
    ChargedTime := 0;
    if Upload then
    begin
      Common.lprintacr(LangStr(952));
      Common.lprintacr(LangStr(953));
    end
    else
    begin
      Common.lprintacr(LangStr(956));
      Common.lprintacr(LangStr(957));
      Common.lprintacr(LangStr(958));
    end;
    for Index := 1 to Count do
    begin
      if Upload then Entry := UploadQueue^[Index]
      else
      begin
        Entry := DownloadQueue^[Index];
        if spd = 'KB' then Rate := Modem.WaitBaud div 10
        else Rate := value(spd) div 10;
        if TransferRateBoost then Rate := Rate + Rate div 10;
        Seconds := Entry.FileSize div Rate;
        Inc(TotalTime, Seconds);
        if not (Entry.FreeTime or (fnodltime in ThisUser.AC)) then Inc(ChargedTime, Seconds);
        Inc(TotalPoints, Entry.Points);
        Inc(TotalSize, Entry.FileSize);
        if not Entry.FreeRatio and not (fnodlratio in ThisUser.AC) then Inc(ChargedSize, Entry.FileSize);
        if not Entry.FreeRatio and not (fnofilepts in ThisUser.AC) then Inc(ChargedPoints, Entry.Points);
      end;
      clearparams;
      setparam(1, cstrl(Index));
      setparam(2, align(Entry.FileName));
      if Entry.FileArea = -1 then setparam(3, LangStr(961))
      else setparam(3, cstrl(Entry.FileArea));
      if not Upload then
      begin
        setparam(4, FormatNumber(Entry.Points, 0));
        setparam(5, FormatNumber(Entry.FileSize, 0));
        setparam(6, ctime(Seconds));
        setparam(7, aonoff((Entry.FreeRatio or (Entry.Points = 0)) or
          (fnofilepts in ThisUser.AC), '-', FormatNumber(Entry.Points, 0)));
        setparam(8, aonoff(Entry.FreeRatio or (fnodlratio in ThisUser.AC),
          '-', FormatNumber(Entry.FileSize, 0)));
        setparam(9, aonoff(Entry.FreeTime or (fnodltime in ThisUser.AC),
          '-', ctime(Seconds)));
      end;
      if Upload then Common.lprintacr(LangStr(954))
      else Common.lprintacr(LangStr(959));
    end;
    if Upload then Common.lprintacr(LangStr(955))
    else
    begin
      Common.lprintacr(LangStr(960));
      clearparams;
      setparam(1, cstrl(Count) + ' ' +
        aonoff(Count = 1, LangStr(90), LangStr(91)));
      setparam(4, FormatNumber(TotalPoints, 0));
      setparam(5, FormatNumber(TotalSize, 0));
      setparam(6, ctime(TotalTime));
      setparam(7, aonoff(ChargedPoints = 0, '-', FormatNumber(ChargedPoints, 0)));
      setparam(8, aonoff(ChargedSize = 0, '-', FormatNumber(ChargedSize, 0)));
      setparam(9, aonoff(ChargedTime = 0, '-', ctime(ChargedTime)));
      Common.lprintacr(LangStr(962));
    end;
  end;
end;

{ Show queue using clearparams. }
procedure ShowQueue(Upload: Boolean);
var
  Count: LongInt;  { Count from numbatchfiles }
begin
  Count := numbatchfiles(Upload);
  clearparams;
  setparam(1, cstrl(Count));
  if Count > 0 then
    if Upload then Common.lprintn(963)
    else Common.lprintn(964);
end;

{ Call ShowQueue from batchinfo. }
procedure batchinfo;
begin
  Common.nl;
  ShowQueue(False);
  ShowQueue(True);
end;

{ List batchfiles and update abort. }
procedure listbatchfiles(Upload: Boolean);
var
  Entry: QueueRec;  { Working QueueRec record }
  Count: Byte;  { Count from numbatchfiles }
  Index: Integer;
  Rate, Seconds, TotalSize, TotalPoints, TotalTime: LongInt;  { Rate, seconds, total size, total points and total time for listbatchfiles }
  ChargedSize, ChargedPoints, ChargedTime: LongInt;  { Charged size, charged points and charged time for listbatchfiles }
begin
  abort := False;
  Common.nl;
  Count := numbatchfiles(Upload);
  if Count = 0 then ShowQueueFull(Upload)
  else
  begin
    TotalSize := 0;
    TotalPoints := 0;
    TotalTime := 0;
    ChargedSize := 0;
    ChargedPoints := 0;
    ChargedTime := 0;
    for Index := 1 to Count do
    begin
      if Upload then Entry := UploadQueue^[Index]
      else Entry := DownloadQueue^[Index];
      if Upload then
      begin
        if Entry.FileArea = -1 then Inc(ChargedSize)
        else Inc(TotalSize);
      end
      else
      begin
        if spd = 'KB' then Rate := Modem.WaitBaud div 10
        else Rate := value(spd) div 10;
        if TransferRateBoost then Rate := Rate + Rate div 10;
        Seconds := Entry.FileSize div Rate;
        Inc(TotalTime, Seconds);
        if not Entry.FreeTime and not (fnodltime in ThisUser.AC) then Inc(ChargedTime, Seconds);
        Inc(TotalPoints, Entry.Points);
        Inc(TotalSize, Entry.FileSize);
        if not Entry.FreeRatio and not (fnodlratio in ThisUser.AC) then Inc(ChargedSize, Entry.FileSize);
        if not Entry.FreeRatio and not (fnofilepts in ThisUser.AC) then Inc(ChargedPoints, Entry.Points);
      end;
    end;
    if Upload then Common.lprintacr(LangStr(965))
    else Common.lprintacr(LangStr(966));
    Common.lprintacr(LangStr(967) + cstrl(Count) + ' ' +
      aonoff(Count = 1, LangStr(90), LangStr(91)));
    if Upload then
    begin
      if TotalSize <> Count then
      begin
        Common.lprintacr(LangStr(968) + cstrl(TotalSize) + ' ' +
          aonoff(TotalSize = 1, LangStr(90), LangStr(91)));
        Common.lprintacr(LangStr(969) + cstrl(ChargedSize) + ' ' +
          aonoff(ChargedSize = 1, LangStr(90), LangStr(91)));
      end;
    end
    else
    begin
      Common.lprintacr(LangStr(970) + FormatNumber(TotalSize, 0) + ' ' +
        aonoff(TotalSize = 1, LangStr(86), LangStr(87)) +
        aonoff(ChargedSize = TotalSize, '', '  (' + LangStr(973) +
          FormatNumber(ChargedSize, 0) + ' ' +
          aonoff(ChargedSize = 1, LangStr(86), LangStr(87)) + ')'));
      if TotalPoints > 0 then
        Common.lprintacr(LangStr(971) + FormatNumber(TotalPoints, 0) + ' ' +
          aonoff(TotalPoints = 1, LangStr(88), LangStr(89)) +
          aonoff(ChargedPoints = TotalPoints, '', '  (' + LangStr(973) +
            FormatNumber(ChargedPoints, 0) + ' ' +
            aonoff(ChargedPoints = 1, LangStr(88), LangStr(89)) + ')'));
      Common.lprintacr(LangStr(972) + ctime(TotalTime) +
        aonoff(ChargedTime = TotalTime, '', '  (' + LangStr(973) +
          ctime(ChargedTime) + ')'));
    end;
    if ThisUser.DefProtocol <> '!' then
    begin
      LoadProtocol(ThisUser.DefProtocol);
      clearparams;
      setparam(1, Protocol.Desc);
      setparam(2, aonoff(Protocol.Batch, LangStr(975), ''));
      if Protocol.Desc <> '' then Common.lprintacr(LangStr(974));
    end;
  end;
  Common.nl;
end;

{ Clear batch and update UploadCount. }
procedure clearbatch(Upload: Boolean);
var
  Count: Integer;  { Count from numbatchfiles }
begin
  showbatch(Upload);
  Count := numbatchfiles(Upload);
  if Count > 0 then
  begin
    if pynq(aonoff(Upload, LangStr(976), LangStr(977)), False) then
    begin
      if Upload then UploadCount := 0
      else DownloadCount := 0;
      Common.lprintn(991);
      if Upload then kill(ConfigDir + '\UPLOAD.QQD')
      else kill(ConfigDir + '\DOWNLOAD.QQD');
    end;
  end
  else
  begin
    Common.nl;
    ShowQueueFull(Upload);
  end;
end;

{ Advance the counter for batchinsert. }
procedure batchinsert(Upload: Boolean; Entry: QueueRec);
var
  Index: Integer;  { Index from numbatchfiles }
begin
  Index := numbatchfiles(Upload);
  if Index = maxqueue then
  begin
    if Upload then Common.lprintn(978)
    else Common.lprintn(979);
  end
  else
  begin
    Inc(Index);
    if Upload then
    begin
      Inc(UploadCount);
      UploadQueue^[Index] := Entry;
    end
    else
    begin
      Inc(DownloadCount);
      DownloadQueue^[Index] := Entry;
    end;
    Common.lprintn(980);
  end;
end;

{ Load batchdesc using UPLOAD.QQD and DOWNLOAD.QQD. }
procedure loadbatchdesc(Upload: Boolean; var Entry: QueueRec; var Description: QueueDescription);
var
  Line: QueueDescText;  { Data read from DescFile }
  DescFile: file of QueueDescText;  { File opened using ConfigDir }
  Index: Integer;  { Index into Description }
  Offset: LongInt;  { Record position for DescFile }
begin
  for Index := 1 to 5 do
  begin
    FillChar(Description[Index].Data, SizeOf(QueueDescText), 0);
    Description[Index].Offset := -1;
    Description[Index].Data.NextOffset := -1;
  end;
  if Upload then Assign(DescFile, ConfigDir + '\UPLOAD.QQD')
  else Assign(DescFile, ConfigDir + '\DOWNLOAD.QQD');
  if Entry.Extended > -1 then
  begin
    OpenFile(DescFile, 64, SizeOf(QueueDescText));
    if IOResult = 0 then
    begin
      {$I+}
      if FileSize(DescFile) > Entry.Extended then
      begin
        Offset := Entry.Extended;
        Index := 0;
        repeat
          Inc(Index);
          Seek(DescFile, Offset);
          Read(DescFile, Line);
          if Line.Line = Entry.FileName then
          begin
            Description[Index].Data := Line;
            Description[Index].Offset := Offset;
          end;
          Offset := Line.NextOffset;
          if FileSize(DescFile) <= Offset then Offset := -1;
        until (Offset = -1) or (Index = 5) or (Line.Line <> Entry.FileName);
      end;
      Close(DescFile);
      {$I-}
    end;
  end;
end;

{ Save batchdesc using UPLOAD.QQD and DOWNLOAD.QQD. }
procedure savebatchdesc(Upload: Boolean; var Entry: QueueRec; var Description: QueueDescription);
var
  Blank: QueueDescText;  { Data read from DescFile }
  DescFile: file of QueueDescText;  { File opened using ConfigDir }
  Index: Integer;  { Index into Description }
  Offset: LongInt;  { Record position for DescFile }
begin
  if Upload then Assign(DescFile, ConfigDir + '\UPLOAD.QQD')
  else Assign(DescFile, ConfigDir + '\DOWNLOAD.QQD');
  Index := 1;
  OpenFile(DescFile, 66, SizeOf(QueueDescText));
  if IOResult = 2 then
  begin
    {$I+}
    Rewrite(DescFile);
    {$I-}
  end;
  for Index := 1 to 5 do Description[Index].Offset := -1;
  Entry.Extended := -1;
  {$I+}
  for Index := 1 to 5 do
  begin
    Offset := -1;
    if Description[Index].Data.Line = '' then
    begin
      FillChar(Description[Index].Data, SizeOf(QueueDescText), 0);
      if Description[Index].Offset <> -1 then
        Offset := Description[Index].Offset;
      Description[Index].Data.NextOffset := -1;
      Description[Index].Offset := -1;
    end
    else if Description[Index].Offset <> -1 then
      Offset := Description[Index].Offset
    else
    begin
      Seek(DescFile, 0);
      while not Eof(DescFile) and (Offset = -1) do
      begin
        Read(DescFile, Blank);
        if Blank.Line = '' then Offset := FilePos(DescFile) - 1;
      end;
      if Offset = -1 then Offset := FileSize(DescFile);
      Description[Index].Offset := Offset;
    end;
    if Offset <> -1 then
    begin
      Seek(DescFile, Offset);
      Write(DescFile, Description[Index].Data);
    end;
  end;
  for Index := 1 to 5 do
  begin
    if Index < 5 then Description[Index].Data.NextOffset := Description[Index + 1].Offset
    else Description[Index].Data.NextOffset := -1;
    if Description[Index].Data.Line <> '' then
    begin
      Seek(DescFile, Description[Index].Offset);
      Write(DescFile, Description[Index].Data);
    end;
  end;
  Entry.Extended := Description[1].Offset;
  Close(DescFile);
  {$I-}
end;

{ Update Entry.Desc and Entry.FileName during ymbadd. }
procedure ymbadd(Upload: Boolean; Desc, FileName, Path: String; Description: QueueDescription;
  Area: Integer; FileSize, Points, Password: LongInt;
  FreeRatio, FreeTime, ReadOnly: Boolean);
var
  Entry: QueueRec;  { Working QueueRec record }
begin
  FillChar(Entry, SizeOf(Entry), 0);
  Entry.Desc := Desc;
  Entry.FileName := FileName;
  Entry.Path := Path;
  Entry.FileArea := Area;
  Entry.FileSize := FileSize;
  Entry.Points := Integer(Points);
  Entry.FreeRatio := FreeRatio;
  Entry.FreeTime := FreeTime;
  Entry.ReadOnly := ReadOnly;
  Entry.FilePw := Password;
  savebatchdesc(Upload, Entry, Description);
  batchinsert(Upload, Entry);
end;

{ Decrease the counter for batchdelete. }
procedure batchdelete(Upload: Boolean; EntryIndex: Byte);
var
  Index: Integer;
  Count: Byte;  { Count for batchdelete }
begin
  if (EntryIndex <= 0) or (EntryIndex > maxqueue) then Exit;
  if Upload then Count := UploadCount
  else Count := DownloadCount;
  for Index := EntryIndex + 1 to Count do
    if Upload then UploadQueue^[Index - 1] := UploadQueue^[Index]
    else DownloadQueue^[Index - 1] := DownloadQueue^[Index];
  if Upload then Dec(UploadCount)
  else Dec(DownloadCount);
end;

{ Test whether Index > 0. }
function RemoveQueueIndex(Upload: Boolean; Index: Integer): Boolean;
begin
  if Index > 0 then
  begin
    batchdelete(Upload, Byte(Index));
    if Upload then Common.lprintn(981)
    else Common.lprintn(982);
  end
  else if Upload then Common.lprintn(983)
    else Common.lprintn(984);
  RemoveQueueIndex := Index > 0;
end;

{ Return the result of RemoveQueueIndex. }
function RemoveQueueName(Upload: Boolean; FileName: String): Boolean;
var
  Index: Integer;  { Index from batchindex }
begin
  Index := batchindex(Upload, FileName);
  RemoveQueueName := RemoveQueueIndex(Upload, Index);
end;

{ Prompt for queue removal and update FileName. }
procedure PromptQueueRemoval(Upload: Boolean);
var
  FileName: String[12];  { File name from align }
  Index, Code: Integer;  { Index and code for PromptQueueRemoval }
begin
  FileName := '';
  inputset(LangStr(985), FileName, 12,
    ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
  if FileName <> '' then
  begin
    Val(FileName, Index, Code);
    if (Code = 0) and ((Index > 0) and (numbatchfiles(Upload) >= Index)) then
    begin
      if RemoveQueueIndex(Upload, Index) then;
    end
    else
    begin
      FileName := align(FileName);
      if RemoveQueueName(Upload, FileName) then;
    end;
  end;
end;

{ Remove batchfiles using ShowQueueFull. }
procedure removebatchfiles(Upload: Boolean);
var
  Key: Char;  { Key for removebatchfiles }
  Done: Boolean;  { Signals completion of the loop }
begin
  if numbatchfiles(Upload) = 0 then
  begin
    Common.nl;
    ShowQueueFull(Upload);
  end
  else
  begin
    Done := False;
    repeat
      listbatchfiles(Upload);
      Common.lpromptn(989);
      onek(Key, '?' + LangStr(990) + #13);
      if Key = '?' then
      begin
        Common.lprintn(986);
        Common.lprintn(987);
        Common.lprintn(988);
      end
      else if LangChar(990, 1) = Key then
      begin
        if not Upload then queuefiles(True)
        else Common.lprintn(992);
      end
      else if LangChar(990, 2) = Key then
      begin
        if numbatchfiles(Upload) > 0 then clearbatch(Upload);
      end
      else if LangChar(990, 3) = Key then
      begin
        if numbatchfiles(Upload) > 0 then PromptQueueRemoval(Upload);
      end
      else if LangChar(990, 4) = Key then
      begin
        if numbatchfiles(Upload) > 0 then showbatch(Upload);
      end
      else if LangChar(990, 5) = Key then Done := True;
    until Done or HangUp;
  end;
  Common.nl;
end;

{ Save batch using UPLOAD.QQQ and DOWNLOAD.QQQ. }
procedure savebatch(Upload: Boolean);
var
  Index: Byte;
begin
  if Upload then Assign(QueueFile, ConfigDir + '\UPLOAD.QQQ')
  else Assign(QueueFile, ConfigDir + '\DOWNLOAD.QQQ');
  {$I+}
  Rewrite(QueueFile);
  if Upload then
    for Index := 1 to UploadCount do Write(QueueFile, UploadQueue^[Index])
  else
    for Index := 1 to DownloadCount do Write(QueueFile, DownloadQueue^[Index]);
  Close(QueueFile);
  {$I-}
end;

{ Load batch using UPLOAD.QQQ and DOWNLOAD.QQQ. }
procedure loadbatch(Upload: Boolean);
begin
  if Upload then Assign(QueueFile, ConfigDir + '\UPLOAD.QQQ')
  else Assign(QueueFile, ConfigDir + '\DOWNLOAD.QQQ');
  OpenFile(QueueFile, 64, SizeOf(QueueRec));
  if Upload then UploadCount := 0
  else DownloadCount := 0;
  if IOResult <= 0 then
  begin
    {$I+}
    while not Eof(QueueFile) do
      if Upload then
      begin
        Inc(UploadCount);
        Read(QueueFile, UploadQueue^[UploadCount]);
      end
      else
      begin
        Inc(DownloadCount);
        Read(QueueFile, DownloadQueue^[DownloadCount]);
      end;
    Close(QueueFile);
    {$I-}
  end;
end;

end.
