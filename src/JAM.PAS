{ JAM message base file management. }
unit JAM;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

var
  JamHeaderFile, JamTextFile, JamIndexFile: File;  { Binary file handle }
  JamLastReadFile: file of JamReadRec;  { File of JamReadRec records }
  JamIndex: JamIndexRec;  { Working JamIndexRec record }
  JamLastRead: JamReadRec;  { Working JamReadRec record }
  JamInfo: JamInfoRec;  { Working JamInfoRec record }
  JamReserve: array[1..8] of Byte;  { JAM reserve table }

function JamDirectory: String;
procedure JamGetRange;
procedure JamErase;
procedure JamOpen(FileName: String);
procedure JamReadHeader(Msg: LongInt);
procedure JamReadMessage(Msg: LongInt);
procedure JamLinkReply(Msg, Parent: LongInt);
procedure JamAddMessage(Msg: LongInt; var ResultNum: LongInt);
procedure JamRewriteHeader(Msg: LongInt);
procedure JamFindLastRead;
procedure RewriteJamMessage(Msg: LongInt; ActiveDelta: ShortInt);
procedure JamUpdateLastRead;
procedure JamMove(Path, FileName: String);
procedure JamRename(Path, FileName: String);
function JamCountMessages(Low, High, Msg: LongInt; B: Boolean): LongInt;
procedure JamUpdateMessage(Msg: LongInt);

implementation

uses
  FILECOPY, MsgCtrl;

{ Locate the directory containing the JAM base. }
function JamDirectory: String;
begin
  if CurrentMsgArea.MsgPath <> '' then
    JamDirectory := CurrentMsgArea.MsgPath
  else
    JamDirectory := Config.MsgPath;
end;

{ Update Path and FileName during JamRename. }
procedure JamRename(Path, FileName: String);
begin
  Path := JamDirectory + Path;
  FileName := JamDirectory + FileName;
  movefile1(Path + '.MSI', FileName + '.MSI');
  movefile1(Path + '.JDT', FileName + '.JDT');
  movefile1(Path + '.JDX', FileName + '.JDX');
  movefile1(Path + '.JLR', FileName + '.JLR');
  movefile1(Path + '.JHR', FileName + '.JHR');
end;

{ Update Path and FileName during JamMove. }
procedure JamMove(Path, FileName: String);
var
  Moved, NoSpace: Boolean;  { Moved and no space flag for JamMove }
begin
  if Path = '' then Path := Config.MsgPath;
  if FileName = '' then FileName := Config.MsgPath;
  if Path <> FileName then
  begin
    Path := Path + CurrentMsgArea.FileName;
    FileName := FileName + CurrentMsgArea.FileName;
    MoveFile(Moved, NoSpace, True, Path + '.MSI', FileName + '.MSI');
    MoveFile(Moved, NoSpace, True, Path + '.JDT', FileName + '.JDT');
    MoveFile(Moved, NoSpace, True, Path + '.JDX', FileName + '.JDX');
    MoveFile(Moved, NoSpace, True, Path + '.JLR', FileName + '.JLR');
    MoveFile(Moved, NoSpace, True, Path + '.JHR', FileName + '.JHR');
  end;
end;

{ Remove the files belonging to the JAM base. }
procedure JamErase;
begin
  kill(JamDirectory + CurrentMsgArea.FileName + '.JDT');
  kill(JamDirectory + CurrentMsgArea.FileName + '.JDX');
  kill(JamDirectory + CurrentMsgArea.FileName + '.JLR');
  kill(JamDirectory + CurrentMsgArea.FileName + '.JHR');
  kill(JamDirectory + CurrentMsgArea.FileName + '.MSI');
end;

{ Update lomsg and himsg during JamGetRange. }
procedure JamGetRange;
begin
  OpenFile(JamHeaderFile, 64, 1);
  OpenFile(JamIndexFile, 64, 1);
  BlockRead(JamHeaderFile, JamInfo, SizeOf(JamInfo));
  lomsg := JamInfo.BaseMsgNum + 0;
  himsg := FileSize(JamIndexFile) div SizeOf(JamIndexRec) - 1 + JamInfo.BaseMsgNum;
  Close(JamIndexFile);
  Close(JamHeaderFile);
end;

{ Update JamInfo.DateCreated and JamInfo.PasswordCRC during JamOpen. }
procedure JamOpen(FileName: String);
begin
  Assign(JamHeaderFile, JamDirectory + FileName + '.JHR');
  OpenFile(JamHeaderFile, 66, 1);
  if IOResult = 2 then
  begin
    {$I+}
    Rewrite(JamHeaderFile, 1);
    FillChar(JamInfo, SizeOf(JamInfo), 0);
    JamInfo.Signature[1] := 'J';
    JamInfo.Signature[2] := 'A';
    JamInfo.Signature[3] := 'M';
    JamInfo.DateCreated := ltime;
    JamInfo.PasswordCRC := -1;
    JamInfo.BaseMsgNum := 1;
    BlockWrite(JamHeaderFile, JamInfo, SizeOf(JamInfo));
    {$I-}
  end;
  {$I+} Close(JamHeaderFile); {$I-}
  Assign(JamTextFile, JamDirectory + FileName + '.JDT');
  OpenFile(JamTextFile, 64, 1);
  if IOResult = 2 then
  begin
    {$I+} Rewrite(JamTextFile, 1); {$I-}
  end;
  {$I+} Close(JamTextFile); {$I-}
  Assign(JamIndexFile, JamDirectory + FileName + '.JDX');
  OpenFile(JamIndexFile, 64, SizeOf(JamIndexRec));
  if IOResult = 2 then
  begin
    {$I+} Rewrite(JamIndexFile); {$I-}
  end;
  {$I+} Close(JamIndexFile); {$I-}
  Assign(JamLastReadFile, JamDirectory + FileName + '.JLR');
  OpenFile(JamLastReadFile, 64, SizeOf(JamReadRec));
  if IOResult = 2 then
  begin
    {$I+} Rewrite(JamLastReadFile); {$I-}
  end;
  {$I+} Close(JamLastReadFile); {$I-}
  Assign(MsgScanFile, JamDirectory + FileName + '.MSI');
  OpenFile(MsgScanFile, 64, SizeOf(MsgScanRec));
  if IOResult = 2 then
  begin
    {$I+} Rewrite(MsgScanFile); {$I-}
  end;
  {$I+} Close(MsgScanFile); {$I-}
end;

{ Update JamLastRead.UserID and JamLastRead.UserCRC during JamFindLastRead. }
procedure JamFindLastRead;
var
  UserName: String[50];  { User name from lowcase }
  Index, NameCRC: LongInt;  { Index and name CRC for JamFindLastRead }
begin
  OpenFile(JamLastReadFile, 66, SizeOf(JamReadRec));
  {$I+}
  JamLastRead.UserID := 0;
  Index := 0;
  if FileSize(JamLastReadFile) > 0 then
    repeat
      Seek(JamLastReadFile, Index);
      Read(JamLastReadFile, JamLastRead);
      Inc(Index);
    until Eof(JamLastReadFile) or (JamLastRead.UserID = ThisUser.UserID);
  if JamLastRead.UserID <> ThisUser.UserID then
  begin
    JamLastRead.UserID := ThisUser.UserID;
    JamLastRead.UserCRC := -1;
  end
  else Dec(Index);
  UserName := lowcase(ThisUser.RealName);
  NameCRC := crc32str(UserName);
  if NameCRC <> JamLastRead.UserCRC then
  begin
    JamLastRead.UserCRC := NameCRC;
    JamLastRead.LastRead := 0;
    JamLastRead.HighRead := 0;
    Seek(JamLastReadFile, Index);
    Write(JamLastReadFile, JamLastRead);
  end;
  mlastread := JamLastRead.LastRead;
  Close(JamLastReadFile);
  {$I-}
end;

{ Update JamLastRead.UserID and JamLastRead.LastRead during JamUpdateLastRead. }
procedure JamUpdateLastRead;
var
  SearchName: String[50];  { Search name for JamUpdateLastRead }
begin
  OpenFile(JamLastReadFile, 66, SizeOf(JamReadRec));
  {$I+}
  JamLastRead.UserID := 0;
  if FileSize(JamLastReadFile) > 0 then
    repeat
      Read(JamLastReadFile, JamLastRead);
    until Eof(JamLastReadFile) or (JamLastRead.UserID = ThisUser.UserID);
  if JamLastRead.UserID = ThisUser.UserID then
  begin
    JamLastRead.LastRead := mlastread;
    JamLastRead.HighRead := mlastread;
    Seek(JamLastReadFile, FilePos(JamLastReadFile) - 1);
    Write(JamLastReadFile, JamLastRead);
  end;
  Close(JamLastReadFile);
  {$I-}
end;

{ Update curmsg during JamReadHeader. }
procedure JamReadHeader(Msg: LongInt);
var
  FileName: String[105];  { File name for JamReadHeader }
begin
  OpenFile(JamIndexFile, 64, 1);
  {$I+} Seek(JamIndexFile, (Msg - JamInfo.BaseMsgNum) * SizeOf(JamIndexRec)); {$I-}
  BlockRead(JamIndexFile, JamIndex, SizeOf(JamIndex));
  curmsg := -1;
  if (IOResult = 0) and (JamIndex.HdrOffset > -1) then
  begin
    OpenFile(JamHeaderFile, 64, 1);
    {$I+}
    Seek(JamHeaderFile, JamIndex.HdrOffset);
    BlockRead(JamHeaderFile, PJamBuffer(mheader)^.Header, SizeOf(JamHdrRec));
    if (PJamBuffer(mheader)^.Header.Signature[1] = 'J') and
       (PJamBuffer(mheader)^.Header.Signature[2] = 'A') and
       (PJamBuffer(mheader)^.Header.Signature[3] = 'M') and
       (PJamBuffer(mheader)^.Header.Signature[4] = #0) then curmsg := Msg;
    FillChar(PJamBuffer(mheader)^.Subfields, 8192, 0);
    if PJamBuffer(mheader)^.Header.SubfieldLen > 8192 then
      PJamBuffer(mheader)^.Header.SubfieldLen := 8192;
    BlockRead(JamHeaderFile, PJamBuffer(mheader)^.Subfields, PJamBuffer(mheader)^.Header.SubfieldLen);
    Close(JamHeaderFile);
    {$I-}
  end;
  {$I+} Close(JamIndexFile); {$I-}
end;

{ Update msglen and curmsg during JamReadMessage. }
procedure JamReadMessage(Msg: LongInt);
var
  FileName: String[105];  { File name for JamReadMessage }
  ReadCount: Word;  { Read count for JamReadMessage }
begin
  JamReadHeader(Msg);
  if curmsg > -1 then
  begin
    OpenFile(JamTextFile, 64, 1);
    {$I+} Seek(JamTextFile, PJamBuffer(mheader)^.Header.TextOffset); {$I-}
    msglen := PJamBuffer(mheader)^.Header.TextLen;
    BlockRead(JamTextFile, msgbuf^, msglen);
    if IOResult > 0 then curmsg := -1;
    {$I+} Close(JamTextFile); {$I-}
  end;
end;

{ Update OldHeader and JamIndex.HdrOffset during RewriteJamMessage. }
procedure RewriteJamMessage(Msg: LongInt; ActiveDelta: ShortInt);
var
  Recipient: String[100];  { Recipient for RewriteJamMessage }
  OldHeader: LongInt;  { Record position for JamHeaderFile }
begin
  OpenFile(JamHeaderFile, 66, 1);
  {$I+}
  if flock(JamHeaderFile, 0, 1) then
  begin
    OpenFile(JamIndexFile, 66, 1);
    BlockRead(JamHeaderFile, JamInfo, SizeOf(JamInfo));
    Seek(JamIndexFile, (Msg - JamInfo.BaseMsgNum) * SizeOf(JamIndexRec));
    BlockRead(JamIndexFile, JamIndex, SizeOf(JamIndex));
    OldHeader := JamIndex.HdrOffset;
    JamIndex.HdrOffset := FileSize(JamHeaderFile);
    Seek(JamIndexFile, (Msg - JamInfo.BaseMsgNum) * SizeOf(JamIndexRec));
    BlockWrite(JamIndexFile, JamIndex, SizeOf(JamIndex));
    Seek(JamHeaderFile, JamIndex.HdrOffset);
    BlockWrite(JamHeaderFile, PJamBuffer(mheader)^.Header, SizeOf(JamHdrRec));
    BlockWrite(JamHeaderFile, PJamBuffer(mheader)^.Subfields, PJamBuffer(mheader)^.Header.SubfieldLen);
    if OldHeader > -1 then
    begin
      Seek(JamHeaderFile, OldHeader);
      PJamBuffer(msgptr)^.Header := PJamBuffer(mheader)^.Header;
      PJamBuffer(msgptr)^.Header.Attribute := PJamBuffer(msgptr)^.Header.Attribute + [jdeleted];
      PJamBuffer(msgptr)^.Header.TextLen := 0;
      BlockWrite(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
    end;
    Inc(JamInfo.ModifyCount);
    JamInfo.ActiveMsgs := ActiveDelta + JamInfo.ActiveMsgs;
    Seek(JamHeaderFile, 0);
    BlockWrite(JamHeaderFile, JamInfo, SizeOf(JamInfo));
    Close(JamIndexFile);
    Close(JamHeaderFile);
    funlock(JamHeaderFile, 0, 1);
  end
  else Close(JamHeaderFile);
  {$I-}
end;

{ Call RewriteJamMessage from JamRewriteHeader. }
procedure JamRewriteHeader(Msg: LongInt);
begin
  RewriteJamMessage(Msg, 0);
end;

{ Call RewriteJamMessage from JamUpdateMessage. }
procedure JamUpdateMessage(Msg: LongInt);
begin
  if 31 in mheader^.attr then RewriteJamMessage(Msg, -1)
  else RewriteJamMessage(Msg, 1);
end;

{ Access ECHOMAIL.JAM and NETMAIL.JAM. }
procedure JamAddMessage(Msg: LongInt; var ResultNum: LongInt);
var
  Recipient: String[100];  { Recipient from lowcase }
begin
  OpenFile(JamHeaderFile, 66, 1);
  {$I+}
  if flock(JamHeaderFile, 0, 1) then
  begin
    BlockRead(JamHeaderFile, JamInfo, SizeOf(JamInfo));
    OpenFile(JamIndexFile, 66, 1);
    OpenFile(JamTextFile, 66, 1);
    Msg := FileSize(JamIndexFile) div SizeOf(JamIndexRec) + JamInfo.BaseMsgNum;
    Seek(JamIndexFile, FileSize(JamIndexFile));
    JamIndex.HdrOffset := FileSize(JamHeaderFile);
    Recipient := lowcase(getsubfield(3, PJamBuffer(msgptr)));
    JamIndex.UserCRC := crc32str(Recipient);
    PJamBuffer(msgptr)^.Header.MsgNum := Msg;
    PJamBuffer(msgptr)^.Header.TextOffset := FileSize(JamTextFile);
    BlockWrite(JamIndexFile, JamIndex, SizeOf(JamIndex));
    Seek(JamHeaderFile, JamIndex.HdrOffset);
    BlockWrite(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
    BlockWrite(JamHeaderFile, PJamBuffer(msgptr)^.Subfields, PJamBuffer(msgptr)^.Header.SubfieldLen);
    Seek(JamTextFile, PJamBuffer(msgptr)^.Header.TextOffset);
    BlockWrite(JamTextFile, msgbuf^, PJamBuffer(msgptr)^.Header.TextLen);
    Seek(JamHeaderFile, 0);
    BlockRead(JamHeaderFile, JamInfo, SizeOf(JamInfo));
    Inc(JamInfo.ModifyCount);
    Inc(JamInfo.ActiveMsgs);
    Seek(JamHeaderFile, 0);
    BlockWrite(JamHeaderFile, JamInfo, SizeOf(JamInfo));
    Close(JamTextFile);
    Close(JamHeaderFile);
    funlock(JamHeaderFile, 0, 1);
    Close(JamIndexFile);
    ResultNum := Msg;
    if Config.WriteScanLog <> '' then
      if CurrentMsgArea.mbtype = 3 then writescanlog('ECHOMAIL.JAM' + '', ResultNum)
      else if CurrentMsgArea.mbtype = 2 then writescanlog('NETMAIL.JAM' + '', ResultNum);
  end
  else Close(JamHeaderFile);
  {$I-}
end;

{ Call OpenFile and BlockRead from JamLinkReply. }
procedure JamLinkReply(Msg, Parent: LongInt);
var
  ReplyIndex: LongInt; { retained local in the retail stack frame }
begin
  OpenFile(JamHeaderFile, 66, 1);
  {$I+}
  if flock(JamHeaderFile, 0, 1) then
  begin
    BlockRead(JamHeaderFile, JamInfo, SizeOf(JamInfo));
    OpenFile(JamIndexFile, 66, 1);
    Seek(JamIndexFile, (Msg - JamInfo.BaseMsgNum) * SizeOf(JamIndexRec));
    BlockRead(JamIndexFile, JamIndex, SizeOf(JamIndex));
    Seek(JamHeaderFile, JamIndex.HdrOffset);
    BlockRead(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
    if PJamBuffer(msgptr)^.Header.Reply1st = 0 then
    begin
      PJamBuffer(msgptr)^.Header.Reply1st := Parent;
      Seek(JamHeaderFile, JamIndex.HdrOffset);
      BlockWrite(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
      Seek(JamIndexFile, (Parent - JamInfo.BaseMsgNum) * SizeOf(JamIndexRec));
      BlockRead(JamIndexFile, JamIndex, SizeOf(JamIndex));
      Seek(JamHeaderFile, JamIndex.HdrOffset);
      BlockRead(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
      PJamBuffer(msgptr)^.Header.ReplyTo := Msg;
      Seek(JamHeaderFile, JamIndex.HdrOffset);
      BlockWrite(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
    end
    else
    begin
      if (PJamBuffer(msgptr)^.Header.Reply1st - JamInfo.BaseMsgNum < 0) or
         (PJamBuffer(msgptr)^.Header.Reply1st - JamInfo.BaseMsgNum > FileSize(JamIndexFile) div SizeOf(JamIndexRec)) then
      begin
        PJamBuffer(msgptr)^.Header.Reply1st := Parent;
        Seek(JamHeaderFile, JamIndex.HdrOffset);
        BlockWrite(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
      end
      else
      begin
        Seek(JamIndexFile, (PJamBuffer(msgptr)^.Header.Reply1st - JamInfo.BaseMsgNum) * SizeOf(JamIndexRec));
        BlockRead(JamIndexFile, JamIndex, SizeOf(JamIndex));
        Seek(JamHeaderFile, JamIndex.HdrOffset);
        BlockRead(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
        while PJamBuffer(msgptr)^.Header.ReplyNext <> 0 do
        begin
          if (PJamBuffer(msgptr)^.Header.ReplyNext - JamInfo.BaseMsgNum < 0) or
             (PJamBuffer(msgptr)^.Header.ReplyNext - JamInfo.BaseMsgNum >=
                FileSize(JamIndexFile) div SizeOf(JamIndexRec)) then Exit;
          Seek(JamIndexFile, (PJamBuffer(msgptr)^.Header.ReplyNext - JamInfo.BaseMsgNum) * SizeOf(JamIndexRec));
          BlockRead(JamIndexFile, JamIndex, SizeOf(JamIndex));
          Seek(JamHeaderFile, JamIndex.HdrOffset);
          BlockRead(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
        end;
        PJamBuffer(msgptr)^.Header.ReplyNext := Parent;
        Seek(JamHeaderFile, JamIndex.HdrOffset);
        BlockWrite(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
      end;
      Seek(JamIndexFile, (Parent - JamInfo.BaseMsgNum) * SizeOf(JamIndexRec));
      BlockRead(JamIndexFile, JamIndex, SizeOf(JamIndex));
      Seek(JamHeaderFile, JamIndex.HdrOffset);
      BlockRead(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
      PJamBuffer(msgptr)^.Header.ReplyTo := Msg;
      Seek(JamHeaderFile, JamIndex.HdrOffset);
      BlockWrite(JamHeaderFile, PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec));
    end;
    Seek(JamHeaderFile, 0);
    BlockRead(JamHeaderFile, JamInfo, SizeOf(JamInfo));
    Seek(JamHeaderFile, 0);
    BlockWrite(JamHeaderFile, JamInfo, SizeOf(JamInfo));
    Close(JamHeaderFile);
    funlock(JamHeaderFile, 0, 1);
    Close(JamIndexFile);
  end
  else Close(JamHeaderFile);
  {$I-}
end;

{ Count messages in the JAM base. }
function JamCountMessages(Low, High, Msg: LongInt; B: Boolean): LongInt;
var
  Index: Integer;
  ReadCount: Integer;  { Read count for JamCountMessages }
  Found: LongInt;  { Indicates a matching entry }
begin
  OpenFile(JamIndexFile, 66, 1);
  {$I+}
  ReadCount := 1;
  Found := 0;
  if Msg < lomsg then Msg := lomsg;
  if Msg > himsg then ReadCount := 0
  else Seek(JamIndexFile, (Msg - JamInfo.BaseMsgNum) * SizeOf(JamIndexRec));
  while not HangUp and (ReadCount <> 0) do
  begin
    BlockRead(JamIndexFile, msgbuf^, Word(-8), ReadCount);
    for Index := 0 to ReadCount div SizeOf(JamIndexRec) - 1 do
    begin
      Move(msgbuf^[Index * SizeOf(JamIndexRec) + 1], JamIndex, SizeOf(JamIndexRec));
      if (JamIndex.UserCRC = Low) or (JamIndex.UserCRC = High) then Inc(Found);
      if not B and (Found <> 0) then
      begin
        ReadCount := 0;
        Break;
      end;
    end;
  end;
  Close(JamIndexFile);
  {$I-}
  JamCountMessages := Found;
end;

end.
