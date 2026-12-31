unit SQUISH;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

{ Backend interfaces recovered from MSGBASE call sites. }

interface

uses Common, MsgCtrl;

procedure SquishGetRange;
procedure SquishErase;
procedure SquishOpen(FileName: String);
procedure SquishReadHeader(Msg: LongInt);
procedure SquishReadMessage(Msg: LongInt);
procedure SquishAddMessage(var ResultNum: LongInt);
procedure LinkSquishFrames(PrevFrame, NextFrame: LongInt);
procedure FreeSquishFrame(var Offset: LongInt);
procedure TakeSquishFrame(var Offset, Capacity: LongInt; TextLength: LongInt);
procedure DeleteSquishMessage(Msg: LongInt);
function FindSquishUID(UniqueID, NumRecords: LongInt): LongInt;
procedure SquishUpdateMessage(Msg: LongInt);
procedure SquishFindLastRead;
procedure SquishUpdateLastRead;
procedure SquishLinkReply(Msg, Parent: LongInt);
procedure MakeSquishHeader(Header: PJamBuffer; var ControlLength: LongInt);
procedure WriteSquishControl(Header: PJamBuffer);
procedure SquishRename(Path, FileName: String);
procedure SquishMove(Path, FileName: String);
procedure SquishMaxMsgs(var First, Last: LongInt);
function SquishCountMessages(Low, High, Msg: LongInt; B: Boolean): LongInt;
function SquishHash(var Name; Len: Byte): LongInt;

implementation

uses
  FILEQUE, FileCopy, BbsUtil;

type
  SquishNameBytes = array[0..255] of Char;

{ Locate the directory containing the Squish base. }
function SquishDirectory: String;
begin
  if CurrentMsgArea.MsgPath <> '' then
    SquishDirectory := CurrentMsgArea.MsgPath
  else
    SquishDirectory := Config.MsgPath;
end;

{ Update Path and FileName during SquishRename. }
procedure SquishRename(Path, FileName: String);
begin
  Path := SquishDirectory + Path;
  FileName := SquishDirectory + FileName;
  movefile1(Path + '.SQI', FileName + '.SQI');
  movefile1(Path + '.SQD', FileName + '.SQD');
  movefile1(Path + '.SQL', FileName + '.SQL');
  movefile1(Path + '.SQB', FileName + '.SQB');
  movefile1(Path + '.MSI', FileName + '.MSI');
end;

{ Update Path and FileName during SquishMove. }
procedure SquishMove(Path, FileName: String);
var
  Moved, NoSpace: Boolean;  { Moved and no space flag for SquishMove }
begin
  if Path = '' then Path := Config.MsgPath;
  if FileName = '' then FileName := Config.MsgPath;
  if Path <> FileName then
  begin
    Path := Path + CurrentMsgArea.FileName;
    FileName := FileName + CurrentMsgArea.FileName;
    MoveFile(Moved, NoSpace, True, Path + '.MSI', FileName + '.MSI');
    MoveFile(Moved, NoSpace, True, Path + '.SQI', FileName + '.SQI');
    MoveFile(Moved, NoSpace, True, Path + '.SQL', FileName + '.SQL');
    MoveFile(Moved, NoSpace, True, Path + '.SQB', FileName + '.SQB');
    MoveFile(Moved, NoSpace, True, Path + '.SQD', FileName + '.SQD');
  end;
end;

{ Remove the files belonging to the Squish base. }
procedure SquishErase;
begin
  kill(SquishDirectory + CurrentMsgArea.FileName + '.SQI');
  kill(SquishDirectory + CurrentMsgArea.FileName + '.SQD');
  kill(SquishDirectory + CurrentMsgArea.FileName + '.SQL');
  kill(SquishDirectory + CurrentMsgArea.FileName + '.SQB');
  kill(SquishDirectory + CurrentMsgArea.FileName + '.MSI');
end;

{ Update Hash and HighBits during SquishHash. }
function SquishHash(var Name; Len: Byte): LongInt;
var
  Hash, HighBits: LongInt;  { Hash and high bits for SquishHash }
  Index: Integer;  { Index for SquishHash }
begin
  Hash := 0;
  Index := 0;
  while (SquishNameBytes(Name)[Index] <> #0) and (Index < Len) do
  begin
    Hash := Hash shl 4;
    Inc(Hash, Ord(tolower(SquishNameBytes(Name)[Index])));
    HighBits := Hash and $F0000000;
    if HighBits <> 0 then
    begin
      Hash := Hash or HighBits;
      HighBits := HighBits shl 24;
      Hash := Hash or HighBits;
    end;
    Inc(Index);
  end;
  SquishHash := Hash and $7FFFFFFF;
end;

{ Update lomsg and himsg during SquishGetRange. }
procedure SquishGetRange;
begin
  OpenFile(SquishDataFile, 64, 1);
  BlockRead(SquishDataFile, SquishBase, SizeOf(SquishBase));
  lomsg := 1;
  himsg := SquishBase.NumMsgs;
  Close(SquishDataFile);
end;

{ Update Locked and SquishBase.Len_SqBase during SquishOpen. }
procedure SquishOpen(FileName: String);
var
  WorkName: String; { Retained in the retail stack frame. }
  Locked: Boolean;  { Locked flag for SquishOpen }
begin
  Locked := False;
  Assign(SquishDataFile, SquishDirectory + FileName + '.SQD');
  OpenFile(SquishDataFile, 66, 1);
  {$I+}
  if IOResult = 2 then
  begin
    Rewrite(SquishDataFile, 1);
    if flock(SquishDataFile, 0, 1) then
    begin
      FillChar(SquishBase, SizeOf(SquishBase), 0);
      SquishBase.Len_SqBase := SizeOf(SquishBase);
      SquishBase.LastMsgID := 1;
      SquishBase.SqHdrSize := SizeOf(SquishFrame);
      SquishBase.EndFrame := SizeOf(SquishBase);
      Locked := True;
    end;
  end
  else if flock(SquishDataFile, 0, 1) then
  begin
    BlockRead(SquishDataFile, SquishBase, SizeOf(SquishBase));
    Locked := True;
  end;
  if Locked then
  begin
    SquishBase.MaxMsgs := CurrentMsgArea.MaxMsgs;
    SquishBase.KeepDays := CurrentMsgArea.MaxDays;
    Seek(SquishDataFile, 0);
    BlockWrite(SquishDataFile, SquishBase, SizeOf(SquishBase));
  end;
  Close(SquishDataFile);
  if Locked then funlock(SquishDataFile, 0, 1);
  Assign(SquishIndexFile, SquishDirectory + FileName + '.SQI');
  OpenFile(SquishIndexFile, 64, SizeOf(SquishIndex));
  if IOResult = 2 then Rewrite(SquishIndexFile);
  Close(SquishIndexFile);
  Assign(SquishLastReadFile, SquishDirectory + FileName + '.SQL');
  OpenFile(SquishLastReadFile, 64, SizeOf(LongInt));
  if IOResult = 2 then Rewrite(SquishLastReadFile);
  Close(SquishLastReadFile);
  Assign(MsgScanFile, SquishDirectory + FileName + '.MSI');
  OpenFile(MsgScanFile, 64, SizeOf(MsgScanRec));
  if IOResult = 2 then Rewrite(MsgScanFile);
  Close(MsgScanFile);
  {$I-}
end;

{ Update Frame.NextMsg and Frame.PrevMsg during LinkSquishFrames. }
procedure LinkSquishFrames(PrevFrame, NextFrame: LongInt);
var
  Frame: SqHdrRec;  { Data read from SquishDataFile }
begin
  {$I+}
  if PrevFrame <> 0 then
  begin
    Seek(SquishDataFile, PrevFrame);
    BlockRead(SquishDataFile, Frame, SizeOf(Frame));
    Frame.NextMsg := NextFrame;
    Seek(SquishDataFile, PrevFrame);
    BlockWrite(SquishDataFile, Frame, SizeOf(Frame));
  end;
  if NextFrame <> 0 then
  begin
    Seek(SquishDataFile, NextFrame);
    BlockRead(SquishDataFile, Frame, SizeOf(Frame));
    Frame.PrevMsg := PrevFrame;
    Seek(SquishDataFile, NextFrame);
    BlockWrite(SquishDataFile, Frame, SizeOf(Frame));
  end;
  {$I-}
end;

{ Free squish frame and update Previous. }
procedure FreeSquishFrame(var Offset: LongInt);
var
  Previous, Next: LongInt;  { Previous and next for FreeSquishFrame }
begin
  {$I+}
  Previous := SquishFrame.PrevMsg;
  Next := SquishFrame.NextMsg;
  LinkSquishFrames(SquishFrame.PrevMsg, SquishFrame.NextMsg);
  SquishFrame.HeaderType := 1;
  SquishFrame.PrevMsg := SquishBase.LastFreeFrame;
  SquishFrame.NextMsg := 0;
  Seek(SquishDataFile, Offset);
  BlockWrite(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
  if SquishBase.LastFreeFrame <> 0 then
  begin
    Seek(SquishDataFile, SquishBase.LastFreeFrame);
    BlockRead(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
    SquishFrame.NextMsg := Offset;
    Seek(SquishDataFile, SquishBase.LastFreeFrame);
    BlockWrite(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
  end;
  SquishBase.LastFreeFrame := Offset;
  if SquishBase.FreeFrame = 0 then SquishBase.FreeFrame := SquishBase.LastFreeFrame;
  if SquishBase.BeginFrame = Offset then SquishBase.BeginFrame := Next;
  if SquishBase.LastFrame = Offset then SquishBase.LastFrame := Previous;
  {$I-}
end;

{ Update Cursor and Offset during TakeSquishFrame. }
procedure TakeSquishFrame(var Offset, Capacity: LongInt; TextLength: LongInt);
var
  Cursor: LongInt;  { Record position for SquishDataFile }
begin
  {$I+}
  Cursor := SquishBase.FreeFrame;
  Offset := 0;
  while (Cursor <> 0) and (Offset = 0) do
  begin
    Seek(SquishDataFile, Cursor);
    BlockRead(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
    if TextLength + msglen + 238 <= SquishFrame.FrameLength then Offset := Cursor;
    Cursor := SquishFrame.NextMsg;
  end;
  if Offset = 0 then
  begin
    Offset := FileSize(SquishDataFile);
    Capacity := TextLength + msglen + 238;
  end
  else
  begin
    Seek(SquishDataFile, Offset);
    BlockRead(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
    if SquishBase.FreeFrame = Offset then SquishBase.FreeFrame := SquishFrame.NextMsg;
    if SquishBase.LastFreeFrame = Offset then SquishBase.LastFreeFrame := SquishFrame.PrevMsg;
    LinkSquishFrames(SquishFrame.PrevMsg, SquishFrame.NextMsg);
    Capacity := SquishFrame.FrameLength;
  end;
  {$I-}
end;

{ Delete squish message and update Offset. }
procedure DeleteSquishMessage(Msg: LongInt);
var
  Index: LongInt;  { Record position for SquishIndexFile }
  Scratch: array[1..4] of Byte; { Retained in the retail stack frame. }
  Offset: LongInt;  { Record position for SquishDataFile }
  Reserved: LongInt; { Retained in the retail stack frame. }
begin
  OpenFile(SquishIndexFile, 66, SizeOf(SquishIndex));
  OpenFile(SquishDataFile, 66, 1);
  {$I+}
  if flock(SquishDataFile, 0, 1) then
  begin
    BlockRead(SquishDataFile, SquishBase, SizeOf(SquishBase));
    Seek(SquishIndexFile, Msg - 1);
    BlockRead(SquishIndexFile, SquishIndex, 1);
    Offset := SquishIndex.MsgPtr;
    Seek(SquishDataFile, Offset);
    BlockRead(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
    FreeSquishFrame(Offset);
    for Index := Msg - 1 to FileSize(SquishIndexFile) - 2 do
    begin
      Seek(SquishIndexFile, Index + 1);
      BlockRead(SquishIndexFile, SquishIndex, 1);
      Seek(SquishIndexFile, Index);
      BlockWrite(SquishIndexFile, SquishIndex, 1);
    end;
    Seek(SquishIndexFile, FileSize(SquishIndexFile) - 1);
    Truncate(SquishIndexFile);
    Dec(SquishBase.NumMsgs);
    Dec(SquishBase.HighMsg);
    Dec(himsg);
    if himsg = 0 then lomsg := 0;
    Seek(SquishDataFile, 0);
    BlockWrite(SquishDataFile, SquishBase, SizeOf(SquishBase));
    funlock(SquishDataFile, 0, 1);
  end;
  Close(SquishDataFile);
  Close(SquishIndexFile);
  {$I-}
end;

{ Compute Middle + 1 for the caller. }
function FindSquishUID(UniqueID, NumRecords: LongInt): LongInt;
var
  Entry: SqIndexRec;  { Data read from SquishIndexFile }
  Low, Middle, High: LongInt;  { Low, middle and high for FindSquishUID }
begin
  {$I+}
  Low := 0;
  High := NumRecords - 1;
  while High >= Low do
  begin
    Middle := Trunc(High + Low) div 2;
    Seek(SquishIndexFile, Middle);
    BlockRead(SquishIndexFile, Entry, 1);
    if UniqueID > Entry.MsgID then Low := Middle + 1
    else if UniqueID < Entry.MsgID then High := Middle - 1
    else High := -2;
  end;
  if High = -2 then FindSquishUID := Middle + 1
  else FindSquishUID := 0;
  {$I-}
end;

{ Update LastRead and UserIndex during SquishFindLastRead. }
procedure SquishFindLastRead;
var
  UserIndex, LastRead: LongInt;  { User index and last read for SquishFindLastRead }
begin
  OpenFile(SquishLastReadFile, 66, SizeOf(LongInt));
  {$I+}
  LastRead := 0;
  UserIndex := FileSize(SquishLastReadFile);
  Seek(SquishLastReadFile, UserIndex);
  while UserIndex <= ThisUser.userID - 1 do
  begin
    Write(SquishLastReadFile, LastRead);
    Inc(UserIndex);
  end;
  Seek(SquishLastReadFile, ThisUser.userID - 1);
  Read(SquishLastReadFile, LastRead);
  Close(SquishLastReadFile);
  OpenFile(SquishIndexFile, 66, SizeOf(SquishIndex));
  if FileSize(SquishIndexFile) > 0 then
  begin
    repeat
      BlockRead(SquishIndexFile, SquishIndex, 1);
    until Eof(SquishIndexFile) or (SquishIndex.MsgID > LastRead);
    mlastread := FilePos(SquishIndexFile);
    if SquishIndex.MsgID > LastRead then Dec(mlastread);
  end
  else mlastread := 0;
  Close(SquishIndexFile);
  {$I-}
end;

{ Update LastRead and SquishIndex.MsgID during SquishUpdateLastRead. }
procedure SquishUpdateLastRead;
var
  LastRead: LongInt;  { Data written to SquishLastReadFile }
begin
  OpenFile(SquishIndexFile, 66, SizeOf(SquishIndex));
  {$I+}
  if himsg = 0 then LastRead := 0
  else if mlastread < lomsg then
  begin
    Seek(SquishIndexFile, 0);
    if FileSize(SquishIndexFile) = 0 then SquishIndex.MsgID := 0
    else BlockRead(SquishIndexFile, SquishIndex, 1);
    LastRead := SquishIndex.MsgID;
  end
  else if mlastread > himsg then
  begin
    Seek(SquishIndexFile, himsg - 1);
    BlockRead(SquishIndexFile, SquishIndex, 1);
    LastRead := SquishIndex.MsgID;
  end
  else
  begin
    Seek(SquishIndexFile, mlastread - 1);
    if FileSize(SquishIndexFile) = 0 then SquishIndex.MsgID := 0
    else BlockRead(SquishIndexFile, SquishIndex, 1);
    LastRead := SquishIndex.MsgID;
  end;
  Close(SquishIndexFile);
  OpenFile(SquishLastReadFile, 65, SizeOf(LongInt));
  Seek(SquishLastReadFile, ThisUser.userID - 1);
  Write(SquishLastReadFile, LastRead);
  Close(SquishLastReadFile);
  {$I-}
end;

{ Update curmsg and ControlOffset during SquishReadHeader. }
procedure SquishReadHeader(Msg: LongInt);
var
  Index, ControlOffset: LongInt;  { Index and control offset for SquishReadHeader }
  ControlLine: String;  { Control line for SquishReadHeader }
  Ch: Char;
begin
  curmsg := -1;
  OpenFile(SquishIndexFile, 66, SizeOf(SquishIndex));
  {$I+} Seek(SquishIndexFile, Msg - 1); {$I-}
  BlockRead(SquishIndexFile, SquishIndex, 1);
  if (IOResult = 0) and (SquishIndex.MsgPtr > -1) then
  begin
    OpenFile(SquishDataFile, 66, 1);
    {$I+}
    if flock(SquishDataFile, 0, 1) then
    begin
      BlockRead(SquishDataFile, SquishBase, SizeOf(SquishBase));
      Seek(SquishDataFile, SquishIndex.MsgPtr);
      BlockRead(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
      if (SquishFrame.SqID = LongInt($AFAE4453)) and (SquishFrame.HeaderType = 0) then
      begin
        BlockRead(SquishDataFile, SquishMessage, SizeOf(SquishMessage));
        FillChar(mheader^, SizeOf(JamHdrRec), 0);
        addsubfield(2, asciiz2str(SquishMessage.MsgFrom, SizeOf(SquishMessage.MsgFrom)), PJamBuffer(mheader));
        addsubfield(3, asciiz2str(SquishMessage.MsgTo, SizeOf(SquishMessage.MsgTo)), PJamBuffer(mheader));
        if (CurrentMsgArea.mbtype <> 1) and (SquishMessage.DestAddr.Zone <> 0) then
          addsubfield(1, addrstr(SquishMessage.DestAddr.Zone, SquishMessage.DestAddr.Net,
            SquishMessage.DestAddr.Node, SquishMessage.DestAddr.Point), PJamBuffer(mheader));
        PJamBuffer(mheader)^.Header.Date := dos2unix(SquishMessage.OrigDate.Time, SquishMessage.OrigDate.Date);
        PJamBuffer(mheader)^.Header.DateProc := dos2unix(SquishMessage.MsgDate.Time, SquishMessage.MsgDate.Date);
        ControlOffset := FilePos(SquishDataFile);
        PJamBuffer(mheader)^.Header.TextOffset := ControlOffset + SquishFrame.CtrlLength;
        PJamBuffer(mheader)^.Header.TextLen := SquishFrame.MsgLength - SizeOf(SquishMessage) - SquishFrame.CtrlLength;
        PJamBuffer(mheader)^.Header.ReplyTo := FindSquishUID(SquishMessage.ReplyTo, SquishBase.NumMsgs);
        PJamBuffer(mheader)^.Header.Reply1st := FindSquishUID(SquishMessage.Replies[1], SquishBase.NumMsgs);
        mheader^.Attr := [];
        if sprivate in SquishMessage.Attribute then Include(mheader^.Attr, 2);
        if scrash in SquishMessage.Attribute then Include(mheader^.Attr, 8);
        if sread in SquishMessage.Attribute then Include(mheader^.Attr, 3);
        if ssent in SquishMessage.Attribute then Include(mheader^.Attr, 4);
        if sfileattach in SquishMessage.Attribute then
        begin
          Include(mheader^.Attr, 13);
          addsubfield(9, asciiz2str(SquishMessage.Subject, SizeOf(SquishMessage.Subject)), PJamBuffer(mheader));
        end
        else addsubfield(6, asciiz2str(SquishMessage.Subject, SizeOf(SquishMessage.Subject)), PJamBuffer(mheader));
        if sintransit in SquishMessage.Attribute then Include(mheader^.Attr, 1);
        if sorphan in SquishMessage.Attribute then Include(mheader^.Attr, 18);
        if skillsent in SquishMessage.Attribute then Include(mheader^.Attr, 5);
        if slocal in SquishMessage.Attribute then Include(mheader^.Attr, 0);
        if shold in SquishMessage.Attribute then Include(mheader^.Attr, 7);
        if sfilereq in SquishMessage.Attribute then Include(mheader^.Attr, 12);
        if sreceiptreq in SquishMessage.Attribute then Include(mheader^.Attr, 16);
        if sconfirmreq in SquishMessage.Attribute then Include(mheader^.Attr, 17);
        if (scrash in SquishMessage.Attribute) and (shold in SquishMessage.Attribute) then
          Include(mheader^.Attr, 10);
        if CurrentMsgArea.mbtype = 3 then
          if sscanned in SquishMessage.Attribute then Include(mheader^.Attr, 4);
        Seek(SquishDataFile, ControlOffset);
        BlockRead(SquishDataFile, msgbuf^, Word(SquishFrame.CtrlLength));
        Index := 1;
        ControlLine := '';
        while Index <= SquishFrame.CtrlLength do
        begin
          Ch := msgbuf^[Index];
          if (Ch = #0) or (Ch = #1) then
          begin
            if ControlLine <> '' then parsekludge(#1 + ControlLine, PJamBuffer(mheader));
            ControlLine := '';
          end
          else ControlLine := ControlLine + Ch;
          if Ch = #0 then Break;
          Inc(Index);
        end;
        if (SquishMessage.OrigAddr.Zone <> 0) and (getsubfield(4, PJamBuffer(mheader)) = '') then
          addsubfield(0, addrstr(SquishMessage.OrigAddr.Zone, SquishMessage.OrigAddr.Net,
            SquishMessage.OrigAddr.Node, SquishMessage.OrigAddr.Point), PJamBuffer(mheader));
        curmsg := Msg;
      end;
      funlock(SquishDataFile, 0, 1);
    end;
    Close(SquishDataFile);
    {$I-}
  end;
  {$I+} Close(SquishIndexFile); {$I-}
end;

{ Update msglen and curmsg during SquishReadMessage. }
procedure SquishReadMessage(Msg: LongInt);
begin
  SquishReadHeader(Msg);
  if curmsg > -1 then
  begin
    OpenFile(SquishDataFile, 66, 1);
    {$I+}
    if flock(SquishDataFile, 0, 1) then
    begin
      Seek(SquishDataFile, PJamBuffer(mheader)^.Header.TextOffset);
      msglen := PJamBuffer(mheader)^.Header.TextLen;
      {$I-}
      BlockRead(SquishDataFile, msgbuf^, Word(msglen));
      if IOResult > 0 then curmsg := -1
      else
        while (msgbuf^[msglen] = #0) and (msglen > 0) do Dec(msglen);
      {$I+}
      funlock(SquishDataFile, 0, 1);
    end;
    Close(SquishDataFile);
    {$I-}
  end;
end;

{ Build squish header and update ControlLength. }
procedure MakeSquishHeader(Header: PJamBuffer; var ControlLength: LongInt);
var
  S: String;
  Index: Word;  { Index into Subfields }
  Field: PJamSubfield;  { Field for MakeSquishHeader }
begin
  Index := 1;
  ControlLength := 0;
  while Index < Header^.Header.SubfieldLen do
  begin
    Field := @Header^.Subfields[Index];
    Move(Header^.Subfields[Index + 8], S[1], Field^.DataLen);
    S[0] := Chr(Field^.DataLen);
    case Field^.FieldID of
      0: if parseaddr(S, SquishMessage.OrigAddr.Zone, SquishMessage.OrigAddr.Net,
            SquishMessage.OrigAddr.Node, SquishMessage.OrigAddr.Point) then ;
      1: if parseaddr(S, SquishMessage.DestAddr.Zone, SquishMessage.DestAddr.Net,
            SquishMessage.DestAddr.Node, SquishMessage.DestAddr.Point) then ;
      2: str2asciiz(S, SquishMessage.MsgFrom, SizeOf(SquishMessage.MsgFrom));
      3: str2asciiz(S, SquishMessage.MsgTo, SizeOf(SquishMessage.MsgTo));
      6: if not (13 in PMsgHdrRec(Header)^.Attr) then
           str2asciiz(S, SquishMessage.Subject, SizeOf(SquishMessage.Subject));
      4: Inc(ControlLength, Field^.DataLen + 1 + Length('MSGID: '));
      5: Inc(ControlLength, Field^.DataLen + 1 + Length('REPLY: '));
      7: Inc(ControlLength, Field^.DataLen + 1 + Length('PID: '));
      8: Inc(ControlLength, Field^.DataLen + 1 + Length('VIA '));
      9: if 13 in PMsgHdrRec(Header)^.Attr then
           str2asciiz(S, SquishMessage.Subject, SizeOf(SquishMessage.Subject));
      2000: Inc(ControlLength, Field^.DataLen + 1);
      2003: Inc(ControlLength, Field^.DataLen + 1 + Length('FLAGS '));
      2004: Inc(ControlLength, Field^.DataLen + 1 + Length('TZUTC: '));
    end;
    Inc(Index, Field^.DataLen + 8);
  end;
  unix2dos(Header^.Header.Date, SquishMessage.OrigDate);
  SquishMessage.MsgDate := SquishMessage.OrigDate;
  SquishMessage.Attribute := [smsgid];
  if 2 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, sprivate);
  if 8 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, scrash);
  if 3 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, sread);
  if 4 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, ssent);
  if 13 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, sfileattach);
  if 1 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, sintransit);
  if 18 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, sorphan);
  if 5 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, skillsent);
  if 0 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, slocal);
  if 7 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, shold);
  if 12 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, sfilereq);
  if 16 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, sreceiptreq);
  if 17 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, sconfirmreq);
  if 10 in PMsgHdrRec(Header)^.Attr then
    SquishMessage.Attribute := SquishMessage.Attribute + [scrash] + [shold];
  if CurrentMsgArea.mbtype = 3 then
    if 4 in PMsgHdrRec(Header)^.Attr then Include(SquishMessage.Attribute, sscanned);
  if ControlLength = 0 then ControlLength := 1;
  Inc(ControlLength);
end;

{ Write squish control and update Written. }
procedure WriteSquishControl(Header: PJamBuffer);
var
  Written, Index: LongInt;  { Written and index for WriteSquishControl }
  Field: PJamSubfield;  { Field for WriteSquishControl }
  S: String;

  { Write line using BlockWrite. }
  procedure WriteLine(Line: String);
  begin
    {$I+}
    Line := #1 + Line;
    BlockWrite(SquishDataFile, Line[1], Length(Line));
    Inc(Written, Length(Line));
    {$I-}
  end;

begin
  {$I+}
  Index := 1;
  Written := 0;
  while Index < Header^.Header.SubfieldLen do
  begin
    Field := @Header^.Subfields[Index];
    Move(Header^.Subfields[Index + 8], S[1], Field^.DataLen);
    S[0] := Chr(Field^.DataLen);
    case Field^.FieldID of
      4: WriteLine('MSGID: ' + S);
      5: WriteLine('REPLY: ' + S);
      7: WriteLine('PID: ' + S);
      8: WriteLine('VIA ' + S);
      2000: WriteLine(S);
      2003: WriteLine('FLAGS ' + S);
      2004: WriteLine('TZUTC: ' + S);
    end;
    Inc(Index, Field^.DataLen + 8);
  end;
  if Written = 0 then WriteLine('');
  S := #0;
  BlockWrite(SquishDataFile, S[1], 1);
  {$I-}
end;

{ Update Offset and SquishMessage.MsgID during SquishUpdateMessage. }
procedure SquishUpdateMessage(Msg: LongInt);
var
  Reserved, Offset, ControlLength: LongInt; { Reserved preserves the retail stack frame. }
begin
  if 31 in mheader^.Attr then DeleteSquishMessage(Msg)
  else
  begin
    OpenFile(SquishDataFile, 66, 1);
    {$I+}
    if flock(SquishDataFile, 0, 1) then
    begin
      OpenFile(SquishIndexFile, 66, SizeOf(SquishIndex));
      Seek(SquishIndexFile, Msg - 1);
      BlockRead(SquishIndexFile, SquishIndex, 1);
      Offset := SquishIndex.MsgPtr;
      MakeSquishHeader(PJamBuffer(mheader), ControlLength);
      FillChar(SquishMessage, SizeOf(SquishMessage), 0);
      SquishMessage.MsgID := SquishIndex.MsgID;
      MakeSquishHeader(PJamBuffer(mheader), ControlLength);
      if ControlLength + msglen + SizeOf(SquishMessage) > SquishFrame.FrameLength then ;
      SquishIndex.Hash := SquishHash(SquishMessage.MsgTo, SizeOf(SquishMessage.MsgTo));
      if PJamBuffer(mheader)^.Header.ReplyTo > 0 then
      begin
        Seek(SquishIndexFile, PJamBuffer(mheader)^.Header.ReplyTo - 1);
        BlockRead(SquishIndexFile, SquishIndex, 1);
        SquishMessage.ReplyTo := SquishIndex.MsgID;
      end;
      if PJamBuffer(mheader)^.Header.Reply1st > 0 then
      begin
        Seek(SquishIndexFile, PJamBuffer(mheader)^.Header.Reply1st - 1);
        BlockRead(SquishIndexFile, SquishIndex, 1);
        SquishMessage.Replies[1] := SquishIndex.MsgID;
      end;
      Seek(SquishDataFile, Offset + SizeOf(SquishFrame));
      BlockWrite(SquishDataFile, SquishMessage, SizeOf(SquishMessage));
      funlock(SquishDataFile, 0, 1);
    end;
    Close(SquishDataFile);
    Close(SquishIndexFile);
    {$I-}
  end;
end;

{ Update Locked and Remaining during SquishMaxMsgs. }
procedure SquishMaxMsgs(var First, Last: LongInt);
var
  Remaining, Limit: LongInt;  { Remaining and limit for SquishMaxMsgs }
  Locked: Boolean;  { Locked from flock }
begin
  OpenFile(SquishDataFile, 66, 1);
  {$I+}
  Locked := flock(SquishDataFile, 0, 1);
  BlockRead(SquishDataFile, SquishBase, SizeOf(SquishBase));
  funlock(SquishDataFile, 0, 1);
  Close(SquishDataFile);
  if Locked then
  begin
    Remaining := SquishBase.NumMsgs;
    Limit := SquishBase.MaxMsgs;
    while (Remaining > Limit) and (Limit > 0) do
    begin
      DeleteSquishMessage(SquishBase.KeepMsgs + 1);
      Dec(Remaining);
      if First > lomsg then Dec(First);
      if Last > lomsg then Dec(Last);
    end;
  end;
  {$I-}
end;

{ Update PrevFrame and SquishIndex.MsgPtr during SquishAddMessage. }
procedure SquishAddMessage(var ResultNum: LongInt);
var
  Offset, PrevFrame, Capacity, ControlLength, Index: LongInt;  { Offset, previous frame, capacity, control length and index for SquishAddMessage }
begin
  if msgbuf^[msglen] <> #0 then
  begin
    msgbuf^[msglen + 1] := #0;
    Inc(msglen);
  end;
  FillChar(SquishMessage, SizeOf(SquishMessage), 0);
  MakeSquishHeader(PJamBuffer(msgptr), ControlLength);
  OpenFile(SquishDataFile, 66, 1);
  {$I+}
  if flock(SquishDataFile, 0, 1) then
  begin
    OpenFile(SquishIndexFile, 66, SizeOf(SquishIndex));
    BlockRead(SquishDataFile, SquishBase, SizeOf(SquishBase));
    Index := FileSize(SquishIndexFile);
    if Index <> 0 then
    begin
      Index := Index - 1;
      repeat
        Seek(SquishIndexFile, Index);
        BlockRead(SquishIndexFile, SquishIndex, 1);
        if SquishIndex.MsgPtr = 0 then Dec(Index);
      until (Index = 0) or (SquishIndex.MsgPtr <> 0);
      Index := Index + 1;
    end;
    TakeSquishFrame(Offset, Capacity, ControlLength);
    PrevFrame := SquishBase.LastFrame;
    FillChar(SquishIndex, SizeOf(SquishIndex), 0);
    SquishIndex.MsgPtr := Offset;
    SquishIndex.MsgID := SquishBase.LastMsgID;
    SquishIndex.Hash := SquishHash(SquishMessage.MsgTo, SizeOf(SquishMessage.MsgTo));
    FillChar(SquishFrame, SizeOf(SquishFrame), 0);
    SquishFrame.SqID := LongInt($AFAE4453);
    SquishFrame.HeaderType := 3;
    SquishFrame.PrevMsg := PrevFrame;
    SquishFrame.FrameLength := Capacity;
    SquishFrame.MsgLength := ControlLength + msglen + SizeOf(SquishMessage);
    SquishFrame.CtrlLength := ControlLength;
    SquishBase.LastFrame := Offset;
    if SquishBase.BeginFrame = 0 then SquishBase.BeginFrame := Offset;
    SquishMessage.MsgID := SquishBase.LastMsgID;
    Seek(SquishDataFile, Offset);
    BlockWrite(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
    SquishBase.EndFrame := FileSize(SquishDataFile) + SquishFrame.FrameLength;
    Inc(SquishBase.LastMsgID);
    Inc(SquishBase.NumMsgs);
    Inc(SquishBase.HighMsg);
    Seek(SquishDataFile, 0);
    BlockWrite(SquishDataFile, SquishBase, SizeOf(SquishBase));
    Seek(SquishDataFile, Offset + SizeOf(SquishFrame));
    BlockWrite(SquishDataFile, SquishMessage, SizeOf(SquishMessage));
    WriteSquishControl(PJamBuffer(msgptr));
    BlockWrite(SquishDataFile, msgbuf^, Word(msglen));
    Seek(SquishIndexFile, Index);
    BlockWrite(SquishIndexFile, SquishIndex, 1);
    SquishFrame.HeaderType := 0;
    Seek(SquishDataFile, Offset);
    BlockWrite(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
    if PrevFrame <> 0 then
    begin
      Seek(SquishDataFile, PrevFrame);
      BlockRead(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
      SquishFrame.NextMsg := Offset;
      Seek(SquishDataFile, PrevFrame);
      BlockWrite(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
    end;
    funlock(SquishDataFile, 0, 1);
    Close(SquishIndexFile);
  end;
  Close(SquishDataFile);
  {$I-}
  ResultNum := Index + 1;
end;

{ Update MsgOffset and ParentOffset during SquishLinkReply. }
procedure SquishLinkReply(Msg, Parent: LongInt);
var
  UniqueID: LongInt;  { Unique ID for SquishLinkReply }
  Reply: Integer;  { Index into Replies }
  MsgOffset, ParentOffset: LongInt;  { Message offset and parent offset for SquishLinkReply }
begin
  OpenFile(SquishDataFile, 66, 1);
  {$I+}
  if flock(SquishDataFile, 0, 1) then
  begin
    OpenFile(SquishIndexFile, 66, SizeOf(SquishIndex));
    Seek(SquishIndexFile, Msg - 1);
    BlockRead(SquishIndexFile, SquishIndex, 1);
    MsgOffset := SquishIndex.MsgPtr;
    Seek(SquishIndexFile, Parent - 1);
    BlockRead(SquishIndexFile, SquishIndex, 1);
    ParentOffset := SquishIndex.MsgPtr;
    Seek(SquishDataFile, ParentOffset);
    BlockRead(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
    if (SquishFrame.SqID = LongInt($AFAE4453)) and (SquishFrame.HeaderType = 0) then
    begin
      BlockRead(SquishDataFile, SquishMessage, SizeOf(SquishMessage));
      UniqueID := SquishMessage.MsgID;
      Seek(SquishDataFile, MsgOffset);
      BlockRead(SquishDataFile, SquishFrame, SizeOf(SquishFrame));
      if (SquishFrame.SqID = LongInt($AFAE4453)) and (SquishFrame.HeaderType = 0) then
      begin
        BlockRead(SquishDataFile, SquishMessage, SizeOf(SquishMessage));
        Reply := 1;
        while Reply < 9 do
        begin
          if SquishMessage.Replies[Reply] = 0 then
          begin
            SquishMessage.Replies[Reply] := UniqueID;
            Reply := 10;
          end;
          Inc(Reply);
        end;
        Seek(SquishDataFile, MsgOffset + SizeOf(SquishFrame));
        BlockWrite(SquishDataFile, SquishMessage, SizeOf(SquishMessage));
        UniqueID := SquishMessage.MsgID;
      end;
      Seek(SquishDataFile, ParentOffset + SizeOf(SquishFrame));
      BlockRead(SquishDataFile, SquishMessage, SizeOf(SquishMessage));
      if SquishMessage.ReplyTo = 0 then
      begin
        SquishMessage.ReplyTo := UniqueID;
        Seek(SquishDataFile, ParentOffset + SizeOf(SquishFrame));
        BlockWrite(SquishDataFile, SquishMessage, SizeOf(SquishMessage));
      end;
    end;
    funlock(SquishDataFile, 0, 1);
    Close(SquishIndexFile);
  end;
  Close(SquishDataFile);
  {$I-}
end;

{ Return Matches after calling OpenFile. }
function SquishCountMessages(Low, High, Msg: LongInt; B: Boolean): LongInt;
var
  Index, Count: Integer;  { Index and count for SquishCountMessages }
  Matches: LongInt;  { Matches for SquishCountMessages }
begin
  OpenFile(SquishIndexFile, 66, SizeOf(SquishIndex));
  {$I+}
  Count := 1;
  Matches := 0;
  if Msg < lomsg then Msg := lomsg;
  if Msg > himsg then Count := 0
  else Seek(SquishIndexFile, Msg - 1);
  while not HangUp and (Count <> 0) do
  begin
    BlockRead(SquishIndexFile, msgbuf^, 65535 div SizeOf(SquishIndex), Count);
    for Index := 0 to Count - 1 do
    begin
      Move(msgbuf^[Index * SizeOf(SquishIndex) + 1], SquishIndex, SizeOf(SquishIndex));
      if (SquishIndex.Hash = Low) or (SquishIndex.Hash = High) then Inc(Matches);
      if not B and (Matches <> 0) then
      begin
        Count := 0;
        Break;
      end;
    end;
  end;
  Close(SquishIndexFile);
  {$I-}
  SquishCountMessages := Matches;
end;

end.
