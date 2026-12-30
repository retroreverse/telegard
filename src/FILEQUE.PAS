unit FILEQUE;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;


type
  QueueDescText = packed record
    Line: String[242];
    NextOffset: LongInt;
    Reserved: array[1..10] of Byte;
  end;
  QueueDescLine = packed record
    Offset: LongInt;
    Data: QueueDescText;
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

function numbatchfiles(Upload: Boolean): Integer;
begin
  if Upload then
    numbatchfiles := UploadCount
  else
    numbatchfiles := DownloadCount;
end;

procedure ShowQueueFull(Upload: Boolean);
begin
  if Upload then
    Common.lprintn($3B6)
  else
    Common.lprintn($3B7);
end;

function batchindex(Upload: Boolean; FileName: String): Integer;
var
  Found, Index: Integer;
  Count: Byte;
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

function inbatch(Upload: Boolean; FileName: String): Boolean;
var
  Found: Boolean;
  Index: Integer;
  Count: Byte;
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

function batchsize(Upload: Boolean): LongInt;
var
  Total: LongInt;
  Index: Integer;
  Count: Byte;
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

function batchpoints(Upload: Boolean): LongInt;
var
  Total: LongInt;
  Index: Integer;
  Count: Byte;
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

function batchtime(Upload: Boolean): LongInt;
var
  Scale, Rate, Total: LongInt;
  Count: Byte;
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

procedure showbatch(Upload: Boolean);
var
  Entry: QueueRec;
  Count: Byte;
  Index: Integer;
  Rate, Seconds, TotalSize, TotalPoints, TotalTime: LongInt;
  ChargedSize, ChargedPoints, ChargedTime: LongInt;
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
      Common.lprintacr(LangStr($3B8));
      Common.lprintacr(LangStr($3B9));
    end
    else
    begin
      Common.lprintacr(LangStr($3BC));
      Common.lprintacr(LangStr($3BD));
      Common.lprintacr(LangStr($3BE));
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
      if Entry.FileArea = -1 then setparam(3, LangStr($3C1))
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
      if Upload then Common.lprintacr(LangStr($3BA))
      else Common.lprintacr(LangStr($3BF));
    end;
    if Upload then Common.lprintacr(LangStr($3BB))
    else
    begin
      Common.lprintacr(LangStr($3C0));
      clearparams;
      setparam(1, cstrl(Count) + ' ' +
        aonoff(Count = 1, LangStr($5A), LangStr($5B)));
      setparam(4, FormatNumber(TotalPoints, 0));
      setparam(5, FormatNumber(TotalSize, 0));
      setparam(6, ctime(TotalTime));
      setparam(7, aonoff(ChargedPoints = 0, '-', FormatNumber(ChargedPoints, 0)));
      setparam(8, aonoff(ChargedSize = 0, '-', FormatNumber(ChargedSize, 0)));
      setparam(9, aonoff(ChargedTime = 0, '-', ctime(ChargedTime)));
      Common.lprintacr(LangStr($3C2));
    end;
  end;
end;

procedure ShowQueue(Upload: Boolean);
var
  Count: LongInt;
begin
  Count := numbatchfiles(Upload);
  clearparams;
  setparam(1, cstrl(Count));
  if Count > 0 then
    if Upload then Common.lprintn($3C3)
    else Common.lprintn($3C4);
end;

procedure batchinfo;
begin
  Common.nl;
  ShowQueue(False);
  ShowQueue(True);
end;

procedure listbatchfiles(Upload: Boolean);
var
  Entry: QueueRec;
  Count: Byte;
  Index: Integer;
  Rate, Seconds, TotalSize, TotalPoints, TotalTime: LongInt;
  ChargedSize, ChargedPoints, ChargedTime: LongInt;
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
    if Upload then Common.lprintacr(LangStr($3C5))
    else Common.lprintacr(LangStr($3C6));
    Common.lprintacr(LangStr($3C7) + cstrl(Count) + ' ' +
      aonoff(Count = 1, LangStr($5A), LangStr($5B)));
    if Upload then
    begin
      if TotalSize <> Count then
      begin
        Common.lprintacr(LangStr($3C8) + cstrl(TotalSize) + ' ' +
          aonoff(TotalSize = 1, LangStr($5A), LangStr($5B)));
        Common.lprintacr(LangStr($3C9) + cstrl(ChargedSize) + ' ' +
          aonoff(ChargedSize = 1, LangStr($5A), LangStr($5B)));
      end;
    end
    else
    begin
      Common.lprintacr(LangStr($3CA) + FormatNumber(TotalSize, 0) + ' ' +
        aonoff(TotalSize = 1, LangStr($56), LangStr($57)) +
        aonoff(ChargedSize = TotalSize, '', '  (' + LangStr($3CD) +
          FormatNumber(ChargedSize, 0) + ' ' +
          aonoff(ChargedSize = 1, LangStr($56), LangStr($57)) + ')'));
      if TotalPoints > 0 then
        Common.lprintacr(LangStr($3CB) + FormatNumber(TotalPoints, 0) + ' ' +
          aonoff(TotalPoints = 1, LangStr($58), LangStr($59)) +
          aonoff(ChargedPoints = TotalPoints, '', '  (' + LangStr($3CD) +
            FormatNumber(ChargedPoints, 0) + ' ' +
            aonoff(ChargedPoints = 1, LangStr($58), LangStr($59)) + ')'));
      Common.lprintacr(LangStr($3CC) + ctime(TotalTime) +
        aonoff(ChargedTime = TotalTime, '', '  (' + LangStr($3CD) +
          ctime(ChargedTime) + ')'));
    end;
    if ThisUser.DefProtocol <> '!' then
    begin
      LoadProtocol(ThisUser.DefProtocol);
      clearparams;
      setparam(1, Protocol.Desc);
      setparam(2, aonoff(Protocol.Batch, LangStr($3CF), ''));
      if Protocol.Desc <> '' then Common.lprintacr(LangStr($3CE));
    end;
  end;
  Common.nl;
end;

procedure clearbatch(Upload: Boolean);
var
  Count: Integer;
begin
  showbatch(Upload);
  Count := numbatchfiles(Upload);
  if Count > 0 then
  begin
    if pynq(aonoff(Upload, LangStr($3D0), LangStr($3D1)), False) then
    begin
      if Upload then UploadCount := 0
      else DownloadCount := 0;
      Common.lprintn($3DF);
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

procedure batchinsert(Upload: Boolean; Entry: QueueRec);
var
  Index: Integer;
begin
  Index := numbatchfiles(Upload);
  if Index = maxqueue then
  begin
    if Upload then Common.lprintn($3D2)
    else Common.lprintn($3D3);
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
    Common.lprintn($3D4);
  end;
end;

procedure loadbatchdesc(Upload: Boolean; var Entry: QueueRec; var Description: QueueDescription);
var
  Line: QueueDescText;
  DescFile: file of QueueDescText;
  Index: Integer;
  Offset: LongInt;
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
    OpenFile(DescFile, $40, SizeOf(QueueDescText));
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

procedure savebatchdesc(Upload: Boolean; var Entry: QueueRec; var Description: QueueDescription);
var
  Blank: QueueDescText;
  DescFile: file of QueueDescText;
  Index: Integer;
  Offset: LongInt;
begin
  if Upload then Assign(DescFile, ConfigDir + '\UPLOAD.QQD')
  else Assign(DescFile, ConfigDir + '\DOWNLOAD.QQD');
  Index := 1;
  OpenFile(DescFile, $42, SizeOf(QueueDescText));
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

procedure ymbadd(Upload: Boolean; Desc, FileName, Path: String; Description: QueueDescription;
  Area: Integer; FileSize, Points, Password: LongInt;
  FreeRatio, FreeTime, ReadOnly: Boolean);
var
  Entry: QueueRec;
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

procedure batchdelete(Upload: Boolean; EntryIndex: Byte);
var
  Index: Integer;
  Count: Byte;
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

function RemoveQueueIndex(Upload: Boolean; Index: Integer): Boolean;
begin
  if Index > 0 then
  begin
    batchdelete(Upload, Byte(Index));
    if Upload then Common.lprintn($3D5)
    else Common.lprintn($3D6);
  end
  else if Upload then Common.lprintn($3D7)
    else Common.lprintn($3D8);
  RemoveQueueIndex := Index > 0;
end;

function RemoveQueueName(Upload: Boolean; FileName: String): Boolean;
var
  Index: Integer;
begin
  Index := batchindex(Upload, FileName);
  RemoveQueueName := RemoveQueueIndex(Upload, Index);
end;

procedure PromptQueueRemoval(Upload: Boolean);
var
  FileName: String[12];
  Index, Code: Integer;
begin
  FileName := '';
  inputset(LangStr($3D9), FileName, 12,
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

procedure removebatchfiles(Upload: Boolean);
var
  Key: Char;
  Done: Boolean;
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
      Common.lpromptn($3DD);
      onek(Key, '?' + LangStr($3DE) + #13);
      if Key = '?' then
      begin
        Common.lprintn($3DA);
        Common.lprintn($3DB);
        Common.lprintn($3DC);
      end
      else if LangChar($3DE, 1) = Key then
      begin
        if not Upload then queuefiles(True)
        else Common.lprintn($3E0);
      end
      else if LangChar($3DE, 2) = Key then
      begin
        if numbatchfiles(Upload) > 0 then clearbatch(Upload);
      end
      else if LangChar($3DE, 3) = Key then
      begin
        if numbatchfiles(Upload) > 0 then PromptQueueRemoval(Upload);
      end
      else if LangChar($3DE, 4) = Key then
      begin
        if numbatchfiles(Upload) > 0 then showbatch(Upload);
      end
      else if LangChar($3DE, 5) = Key then Done := True;
    until Done or HangUp;
  end;
  Common.nl;
end;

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

procedure loadbatch(Upload: Boolean);
begin
  if Upload then Assign(QueueFile, ConfigDir + '\UPLOAD.QQQ')
  else Assign(QueueFile, ConfigDir + '\DOWNLOAD.QQQ');
  OpenFile(QueueFile, $40, SizeOf(QueueRec));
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
