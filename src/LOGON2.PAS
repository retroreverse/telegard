unit LOGON2;

{ Logon lookup, message receipts and account updates. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, SysopLog;

function finduser(var Name: String): LongInt;
procedure DoIEMSI(var Name, Reply: String; var Position: LongInt; CheckIEMSI: Boolean);
function searchuser(S: String; B: Boolean): LongInt; { $1671 }

procedure AddUserIdx(Name: String; UserNum: LongInt);
procedure DeleteUserIdx(Name: String);
function FindAreaIdx(Name: String; MessageArea, ReturnPosition: Boolean): LongInt;
procedure AddAreaIdx(Name: String; MessageArea: Boolean; Area: LongInt);

procedure DeleteAreaIdx(Name: String; MessageArea: Boolean);
procedure ShiftAreaIdx(First, Delta: LongInt; MessageArea: Boolean);
procedure MoveAreaIdx(Destination, Source: LongInt; MessageArea: Boolean);
procedure AddUserID(UserID, UserNum: LongInt);

procedure DeleteUserID(UserID: LongInt);
procedure NextUserID(var UserID: LongInt);
function QWKAreaName(AreaID: LongInt): String;

procedure AddQWKIdx(AreaID: LongInt; Name: String);

procedure NextQWKNumber(var Number: LongInt);
function FindFileIdx(Name: String; Flag: Boolean): LongInt;
function FindFileMask(Mask: String): LongInt;
procedure AddFileIdx(Name: String; Area: LongInt);

procedure DeleteFileIdx(Name: String);
procedure rsm(Show: Boolean);
procedure sendmsguser(First, Second: String);
procedure ssm(UserID: LongInt; S: astr);

procedure ssmnode(Node, UserId: LongInt; Mode: Byte; Msg: astr); { $3A21 }

function checknodemsg(Node: LongInt): Boolean; { $381D }
function PackDelta(A, B, C, D, E, F, G: LongInt): String;
procedure AdjustUser(UserID: LongInt; Delta: String);

procedure ApplyDelta(Delta: String; var User: UserRec);

function FindUserID(UserID: LongInt; ReturnPosition: Boolean): LongInt;
function FindQWKArea(AreaID: LongInt): LongInt;

function BytePower(Base, Exponent: Byte): LongInt;
function HexValue(S: String): LongInt;

implementation

uses
  CRC32, Common3, FileUtil, Fossil;

function FindAreaIdx(Name: String; MessageArea, ReturnPosition: Boolean): LongInt;
var
  Low, Middle, High, Start: LongInt;
  IndexFile: file of AreaIdxRec;
  Entry: AreaIdxRec;
begin
  Name := allcaps(Name);
  if MessageArea then Assign(IndexFile, Config.DataPath + 'MAREAS.IDX')
  else Assign(IndexFile, Config.DataPath + 'FAREAS.IDX');
  OpenFile(IndexFile, $40, SizeOf(AreaIdxRec));
  {$I+}
  Read(IndexFile, Entry);
  Start := Entry.Number;
  Low := 1;
  High := Start - 1;
  while High >= Low do
  begin
    Middle := Trunc(High + Low) div 2;
    Seek(IndexFile, Middle);
    Read(IndexFile, Entry);
    if Name > Entry.Name then Low := Middle + 1
    else if Name < Entry.Name then High := Middle - 1
    else High := -2;
  end;
  if High = -2 then
  begin
    if ReturnPosition then FindAreaIdx := FilePos(IndexFile) - 1
    else FindAreaIdx := Entry.Number;
  end
  else
  begin
    Seek(IndexFile, Start);
    while not Eof(IndexFile) do
    begin
      Read(IndexFile, Entry);
      if Entry.Name = Name then
      begin
        if ReturnPosition then FindAreaIdx := FilePos(IndexFile) - 1
        else FindAreaIdx := Entry.Number;
        Start := -1;
        Break;
      end;
    end;
    if Start <> -1 then FindAreaIdx := -1;
  end;
  Close(IndexFile);
  {$I-}
end;

procedure AddAreaIdx(Name: String; MessageArea: Boolean; Area: LongInt);
var
  Position: LongInt;
  IndexFile: file of AreaIdxRec;
  Entry: AreaIdxRec;
begin
  if Name <> '' then
  begin
    Name := allcaps(Name);
    Position := FindAreaIdx(Name, MessageArea, True);
    if MessageArea then Assign(IndexFile, Config.DataPath + 'MAREAS.IDX')
    else Assign(IndexFile, Config.DataPath + 'FAREAS.IDX');
    OpenFile(IndexFile, $42, SizeOf(AreaIdxRec));
    {$I+}
    if Position < 0 then Position := FileSize(IndexFile);
    FillChar(Entry, SizeOf(Entry), 0);
    Entry.Name := Name;
    Entry.Number := Area;
    Seek(IndexFile, Position);
    Write(IndexFile, Entry);
    Close(IndexFile);
    {$I-}
  end;
end;

procedure DeleteAreaIdx(Name: String; MessageArea: Boolean);
var
  Position: LongInt;
  IndexFile: file of AreaIdxRec;
  Entry: AreaIdxRec;
begin
  Position := FindAreaIdx(Name, MessageArea, True);
  if Position >= 0 then
  begin
    if MessageArea then Assign(IndexFile, Config.DataPath + 'MAREAS.IDX')
    else Assign(IndexFile, Config.DataPath + 'FAREAS.IDX');
    OpenFile(IndexFile, $42, SizeOf(AreaIdxRec));
    {$I+}
    Seek(IndexFile, Position);
    Read(IndexFile, Entry);
    Entry.Number := -1;
    Seek(IndexFile, Position);
    Write(IndexFile, Entry);
    Close(IndexFile);
    {$I-}
  end;
end;

procedure ShiftAreaIdx(First, Delta: LongInt; MessageArea: Boolean);
var
  IndexFile: file of AreaIdxRec;
  Entry: AreaIdxRec;
begin
  if MessageArea then Assign(IndexFile, Config.DataPath + 'MAREAS.IDX')
  else Assign(IndexFile, Config.DataPath + 'FAREAS.IDX');
  OpenFile(IndexFile, $42, SizeOf(AreaIdxRec));
  {$I+}
  Seek(IndexFile, 1);
  while not Eof(IndexFile) do
  begin
    Read(IndexFile, Entry);
    if Entry.Number >= First then
    begin
      Entry.Number := Entry.Number + Delta;
      Seek(IndexFile, FilePos(IndexFile) - 1);
      Write(IndexFile, Entry);
    end;
  end;
  Close(IndexFile);
  {$I-}
end;

procedure MoveAreaIdx(Destination, Source: LongInt; MessageArea: Boolean);
var
  IndexFile: file of AreaIdxRec;
  Entry: AreaIdxRec;
begin
  if MessageArea then Assign(IndexFile, Config.DataPath + 'MAREAS.IDX')
  else Assign(IndexFile, Config.DataPath + 'FAREAS.IDX');
  OpenFile(IndexFile, $42, SizeOf(AreaIdxRec));
  {$I+}
  Seek(IndexFile, 1);
  while not Eof(IndexFile) do
  begin
    Read(IndexFile, Entry);
    if Entry.Number = Source then
    begin
      Entry.Number := Destination;
      Seek(IndexFile, FilePos(IndexFile) - 1);
      Write(IndexFile, Entry);
    end
    else if ((Destination < Source) and (Entry.Number >= Destination)) and (Entry.Number < Source) then
    begin
      Inc(Entry.Number);
      Seek(IndexFile, FilePos(IndexFile) - 1);
      Write(IndexFile, Entry);
    end
    else if ((Destination > Source) and (Entry.Number > Source)) and (Entry.Number <= Destination) then
    begin
      Dec(Entry.Number);
      Seek(IndexFile, FilePos(IndexFile) - 1);
      Write(IndexFile, Entry);
    end;
  end;
  Close(IndexFile);
  {$I-}
end;

function FindFileIdx(Name: String; Flag: Boolean): LongInt;
var
  Low, Middle, High, Start: LongInt;
  IndexFile: file of FileIdxRec;
  Entry: FileIdxRec;
begin
  Name := allcaps(Name);
  Assign(IndexFile, Config.DataPath + 'FILES.IDX');
  OpenFile(IndexFile, $40, SizeOf(FileIdxRec));
  {$I+}
  Read(IndexFile, Entry);
  Start := Entry.FileBase;
  Low := 1;
  High := Start - 1;
  while High >= Low do
  begin
    Middle := Trunc(High + Low) div 2;
    Seek(IndexFile, Middle);
    Read(IndexFile, Entry);
    if Name > Entry.FileName then Low := Middle + 1
    else if Name < Entry.FileName then High := Middle - 1
    else High := -2;
  end;
  if High = -2 then
  begin
    if Flag then FindFileIdx := FilePos(IndexFile) - 1
    else FindFileIdx := Entry.FileBase;
  end
  else
  begin
    Seek(IndexFile, Start);
    while not Eof(IndexFile) do
    begin
      Read(IndexFile, Entry);
      if Entry.FileName = Name then
      begin
        if Flag then FindFileIdx := FilePos(IndexFile) - 1
        else FindFileIdx := Entry.FileBase;
        Start := -1;
        Break;
      end;
    end;
    if Start <> -1 then FindFileIdx := -1;
  end;
  Close(IndexFile);
  {$I-}
end;

function FindFileMask(Mask: String): LongInt;
var
  Low, Middle, High, Start: LongInt;
  IndexFile: file of FileIdxRec;
  Entry: FileIdxRec;
begin
  Mask := allcaps(stripext(Mask));
  Assign(IndexFile, Config.DataPath + 'FILES.IDX');
  OpenFile(IndexFile, $40, SizeOf(FileIdxRec));
  {$I+}
  Read(IndexFile, Entry);
  Start := Entry.FileBase;
  Low := 1;
  High := Start - 1;
  while High >= Low do
  begin
    Middle := Trunc(High + Low) div 2;
    Seek(IndexFile, Middle);
    Read(IndexFile, Entry);
    if Mask > stripext(Entry.FileName) then Low := Middle + 1
    else if Mask < stripext(Entry.FileName) then High := Middle - 1
    else High := -2;
  end;
  if High = -2 then
  begin
    High := FilePos(IndexFile) - 1;
    while (stripext(Entry.FileName) = Mask) and (High >= 1) do
    begin
      Dec(High);
      Seek(IndexFile, High);
      Read(IndexFile, Entry);
    end;
    FindFileMask := High + 1;
  end
  else FindFileMask := -3;
  Close(IndexFile);
  {$I-}
end;

procedure AddFileIdx(Name: String; Area: LongInt);
var
  Position: LongInt;
  IndexFile: file of FileIdxRec;
  Entry: FileIdxRec;
begin
  if Name <> '' then
  begin
    Position := FindFileIdx(Name, True);
    Assign(IndexFile, Config.DataPath + 'FILES.IDX');
    OpenFile(IndexFile, $42, SizeOf(FileIdxRec));
    {$I+}
    if Position < 0 then Position := FileSize(IndexFile);
    FillChar(Entry, SizeOf(Entry), 0);
    Entry.FileName := Name;
    Entry.FileBase := Area;
    Seek(IndexFile, Position);
    Write(IndexFile, Entry);
    Close(IndexFile);
    {$I-}
  end;
end;

procedure DeleteFileIdx(Name: String);
var
  Position: LongInt;
  IndexFile: file of FileIdxRec;
  Entry: FileIdxRec;
begin
  Position := FindFileIdx(Name, True);
  if Position >= 0 then
  begin
    Assign(IndexFile, Config.DataPath + 'FILES.IDX');
    OpenFile(IndexFile, $42, SizeOf(FileIdxRec));
    {$I+}
    Seek(IndexFile, Position);
    Read(IndexFile, Entry);
    Entry.FileBase := -1;
    Seek(IndexFile, Position);
    Write(IndexFile, Entry);
    Close(IndexFile);
    {$I-}
  end;
end;

function FindQWKArea(AreaID: LongInt): LongInt;
var
  Low, Middle, High, Start: LongInt;
  IndexFile: file of QWKIdxRec;
  Entry: QWKIdxRec;
begin
  Assign(IndexFile, Config.DataPath + 'QWK.IDX');
  OpenFile(IndexFile, $40, SizeOf(QWKIdxRec));
  {$I+}
  Read(IndexFile, Entry);
  Start := Entry.AreaNum;
  Low := 1;
  High := Start - 1;
  while High >= Low do
  begin
    Middle := Trunc(High + Low) div 2;
    Seek(IndexFile, Middle);
    Read(IndexFile, Entry);
    if Entry.AreaNum < AreaID then Low := Middle + 1
    else if Entry.AreaNum > AreaID then High := Middle - 1
    else High := -2;
  end;
  if High = -2 then FindQWKArea := FilePos(IndexFile) - 1
  else
  begin
    Seek(IndexFile, Start);
    while not Eof(IndexFile) do
    begin
      Read(IndexFile, Entry);
      if Entry.AreaNum = AreaID then
      begin
        FindQWKArea := FilePos(IndexFile) - 1;
        Start := -1;
        Break;
      end;
    end;
    if Start <> -1 then FindQWKArea := -1;
  end;
  Close(IndexFile);
  {$I-}
end;

function QWKAreaName(AreaID: LongInt): String;
var
  Low, Middle, High, Start: LongInt;
  IndexFile: file of QWKIdxRec;
  Entry: QWKIdxRec;
begin
  Assign(IndexFile, Config.DataPath + 'QWK.IDX');
  OpenFile(IndexFile, $40, SizeOf(QWKIdxRec));
  {$I+}
  Read(IndexFile, Entry);
  Start := Entry.AreaNum;
  Low := 1;
  High := Start - 1;
  while High >= Low do
  begin
    Middle := Trunc(High + Low) div 2;
    Seek(IndexFile, Middle);
    Read(IndexFile, Entry);
    if Entry.AreaNum < AreaID then Low := Middle + 1
    else if Entry.AreaNum > AreaID then High := Middle - 1
    else High := -2;
  end;
  if High = -2 then QWKAreaName := Entry.AreaTag
  else
  begin
    Seek(IndexFile, Start);
    while not Eof(IndexFile) do
    begin
      Read(IndexFile, Entry);
      if Entry.AreaNum = AreaID then
      begin
        QWKAreaName := Entry.AreaTag;
        Start := -1;
        Break;
      end;
    end;
    if Start <> -1 then QWKAreaName := '';
  end;
  Close(IndexFile);
  {$I-}
end;

procedure AddQWKIdx(AreaID: LongInt; Name: String);
var
  Position: LongInt;
  IndexFile: file of QWKIdxRec;
  Entry: QWKIdxRec;
begin
  if Name <> '' then
  begin
    Name := allcaps(Name);
    Position := FindQWKArea(AreaID);
    Assign(IndexFile, Config.DataPath + 'QWK.IDX');
    OpenFile(IndexFile, $42, SizeOf(QWKIdxRec));
    {$I+}
    if Position < 0 then Position := FileSize(IndexFile);
    FillChar(Entry, SizeOf(Entry), 0);
    Entry.AreaNum := AreaID;
    Entry.AreaTag := Name;
    Seek(IndexFile, Position);
    Write(IndexFile, Entry);
    Close(IndexFile);
    {$I-}
  end;
end;

function searchuser(S: String; B: Boolean): LongInt; { $1671 }
var
  Low, Middle, High, Start: LongInt;
  Entry: UserIdxRec;
begin
  S := allcaps(S);
  OpenFile(UserNameIndex, $40, SizeOf(UserIdxRec));
  {$I+}
  Read(UserNameIndex, Entry);
  Start := Entry.Number;
  Low := 1;
  High := Start - 1;
  while High >= Low do
  begin
    Middle := Trunc(High + Low) div 2;
    Seek(UserNameIndex, Middle);
    Read(UserNameIndex, Entry);
    if S > Entry.Name then Low := Middle + 1
    else if S < Entry.Name then High := Middle - 1
    else High := -2;
  end;
  if High = -2 then
  begin
    if B then searchuser := FilePos(UserNameIndex) - 1
    else searchuser := Entry.Number;
  end
  else
  begin
    Seek(UserNameIndex, Start);
    while not Eof(UserNameIndex) do
    begin
      Read(UserNameIndex, Entry);
      if Entry.Name = S then
      begin
        if B then searchuser := FilePos(UserNameIndex) - 1
        else searchuser := Entry.Number;
        Start := -1;
        Break;
      end;
    end;
    if Start <> -1 then searchuser := -1;
  end;
  Close(UserNameIndex);
  {$I-}
end;

function FindUserID(UserID: LongInt; ReturnPosition: Boolean): LongInt;
var
  Low, Middle, High, Start: LongInt;
  Entry: IDIdxRec;
begin
  OpenFile(UserIDIndex, $40, SizeOf(IDIdxRec));
  {$I+}
  Read(UserIDIndex, Entry);
  Start := Entry.Number;
  Low := 1;
  High := Start - 1;
  while High >= Low do
  begin
    Middle := Trunc(High + Low) div 2;
    Seek(UserIDIndex, Middle);
    Read(UserIDIndex, Entry);
    if UserID > Entry.UserID then Low := Middle + 1
    else if UserID < Entry.UserID then High := Middle - 1
    else High := -2;
  end;
  if High = -2 then
  begin
    if ReturnPosition then FindUserID := FilePos(UserIDIndex) - 1
    else FindUserID := Entry.Number;
  end
  else
  begin
    Seek(UserIDIndex, Start);
    while not Eof(UserIDIndex) do
    begin
      Read(UserIDIndex, Entry);
      if Entry.UserID = UserID then
      begin
        if ReturnPosition then FindUserID := FilePos(UserIDIndex) - 1
        else FindUserID := Entry.Number;
        Start := -1;
        Break;
      end;
    end;
    if Start <> -1 then FindUserID := -1;
  end;
  Close(UserIDIndex);
  {$I-}
end;

function BytePower(Base, Exponent: Byte): LongInt;
var
  I: Integer;
  Value: LongInt;
begin
  Value := 1;
  for I := 1 to Exponent do Value := Base * Value;
  BytePower := Value;
end;

function HexValue(S: String): LongInt;
var
  I: Integer;
  Value: LongInt;
begin
  Value := 0;
  for I := Length(S) downto 1 do
    Value := Pos(S[I], '123456789ABCDEF') * BytePower(16, Length(S) - I) + Value;
  HexValue := Value;
end;

procedure DoIEMSI(var Name, Reply: String; var Position: LongInt; CheckIEMSI: Boolean);
var
  Received, Password: String;
  Attempts: Byte;
  ReservedTimer: array[1..5] of Byte;
  AttemptStart, StartTime: LongInt;
  ClientPacket, Packet: array[1..2048] of Char;
  Field: String[70];
  EscapedByte: String[2];
  SessionFile: File;
  LengthText, Checksum: String;
  PayloadLength, FieldPosition, PacketPosition, EscapePosition, ClientLength, PacketLength: Word;

  function PacketCRC(var Buffer; Count: Word): String;
  var
    CRC: LongInt;
  begin
    CRC := -1;
    CRC := UpdateCRC32(CRC, Buffer, Count);
    PacketCRC := hexlong(CRC);
  end;

  procedure AppendPacket(S: String);
  var
    I: Integer;
  begin
    for I := 1 to Length(S) do
    begin
      Inc(PacketLength);
      Packet[PacketLength] := S[I];
    end;
  end;

  procedure InsertPacket(At: Word; S: String);
  var
    I: Integer;
  begin
    for I := PacketLength downto At do Packet[I + Length(S)] := Packet[I];
    for I := 1 to Length(S) do
    begin
      Inc(PacketLength);
      Packet[LongInt(At) + LongInt(I) - 1] := S[I];
    end;
  end;

begin
  Received := '';
  Password := '';
  iemsiok := 0;
  if spd = 'KB' then lpromptn($156)
  else if (not HangUp) and CheckIEMSI then
  begin
    useron := True;
    WriteConsoleText(' Attempting IEMSI connection . . .');
    useron := False;
    Attempts := 0;
    StartTime := ltime;
    Received := '**EMSI_ICI';
    while ((ltime - StartTime < 60) and (Attempts < 3)) and (Received <> EMSI_ACK) and (Received <> EMSI_IIR) and
          (iemsiok = 0) and (not HangUp) do
    begin
      if Received = '**EMSI_ICI' then Com_Tx_String(EMSI_IRQ + #13);
      sprompt(#13);
      Com_Tx_String(replicate(' ', Length(EMSI_IRQ)) + #13);
      lpromptn($156);
      AttemptStart := ltime;
      Inc(Attempts);
      Received := '';
      while (Received <> '**EMSI_ICI') and (Received <> EMSI_IIR) and
            (ltime - AttemptStart < 20) and (ltime - StartTime < 60) and (not HangUp) and
            ((Received = '') or (Received[1] = '*')) do
        if not Com_Rx_Empty then Received := Received + UpCase(Com_Rx);
      if Received = '**EMSI_ICI' then
      begin
        useron := True;
        WriteConsoleText(' Receiving IEMSI Client Packet . . .');
        useron := False;
        PacketLength := 0;
        AppendPacket('EMSI_ICI');
        LengthText := '';
        while ((ltime - AttemptStart < 20) and (Length(LengthText) < 4)) and
              (ltime - StartTime < 60) and (not HangUp) do
          if not Com_Rx_Empty then
          begin
            Inc(PacketLength);
            Packet[PacketLength] := Com_Rx;
            LengthText := LengthText + Packet[PacketLength];
          end;
        PacketPosition := 0;
        while (PacketPosition < HexValue(LengthText)) and (ltime - AttemptStart < 20)
          and (ltime - StartTime < 60) and (not HangUp) do
          if not Com_Rx_Empty then
          begin
            Inc(PacketLength);
            Inc(PacketPosition);
            Packet[PacketLength] := Com_Rx;
          end;
        Checksum := '';
        while ((ltime - AttemptStart < 20) and (Length(Checksum) < 8)) and
              (ltime - StartTime < 60) and (not HangUp) do
          if not Com_Rx_Empty then Checksum := Checksum + Com_Rx;
        Com_Flush_Rx;
        if PacketCRC(Packet, PacketLength) = allcaps(Checksum) then
        begin
          Com_Tx_String(EMSI_ACK + #13);
          iemsiok := 1;
          Received := '';
          ClientPacket := Packet;
          ClientLength := PacketLength;
        end
        else Com_Tx_String(EMSI_NAK + #13);
      end;
      if (Length(Received) > 0) and (Received[1] <> '*') then
      begin
        useron := True;
        WriteConsoleText(' Waiting for user to login . . .');
        useron := False;
        if (Received[1] = #13) or (Received[1] = #8) or (Received[1] = #27) or (Received[1] = #10) then Received := '';
        Break;
      end;
    end;
  end
  else
  begin
    useron := True;
    WriteConsoleText(' Waiting for user to login . . .');
    useron := False;
    lpromptn($156);
  end;
  if iemsiok <> 0 then
  begin
    useron := True;
    WriteConsoleText(' Sending IEMSI Server(BBS) Packet . . .');
    useron := False;
    iemsiok := 0;
    Attempts := 0;
    StartTime := ltime;
    Received := '';
    while ((ltime - StartTime < 60) and (Attempts < 3)) and (Received <> EMSI_IIR) and (iemsiok = 0) and (not HangUp) do
    begin
      PacketLength := 0;
      AppendPacket('{Telegard,' + BBSVersionText + RegistrationName + ',}');
      AppendPacket('{' + Config.BBSName + '}');
      AppendPacket('{' + Config.BBSLocation + '}');
      AppendPacket('{' + Config.SysopName + '}');
      AppendPacket('{' + hexlong(ltime) + '}');
      AppendPacket('{' + verline(2) + '}');
      AppendPacket('{}{}');
      PayloadLength := PacketLength;
      InsertPacket(1, 'EMSI_ISI');
      InsertPacket(9, hexint(PayloadLength));
      Com_Tx_String('**');
      for PacketPosition := 1 to PacketLength do Com_Tx(Packet[PacketPosition]);
      Com_Tx_String(PacketCRC(Packet, PacketLength) + #13);
      AttemptStart := ltime;
      Inc(Attempts);
      Received := '';
      while (Received <> EMSI_ACK) and (Received <> EMSI_NAK) and (Received <> EMSI_IIR) and
            (ltime - AttemptStart < 20) and (ltime - StartTime < 60) and (not HangUp) do
        if not Com_Rx_Empty then Received := Received + Com_Rx;
      if Received = EMSI_ACK then iemsiok := 1;
    end;
    Received := '';
  end;
  if iemsiok <> 0 then
  begin
    FieldPosition := 13;
    PacketPosition := 0;
    AttemptStart := ltime;
    Field := '';
    while ((FieldPosition <= ClientLength) and (PacketPosition <= 13)) and
          (ltime - AttemptStart < 15) and (not HangUp) do
    begin
      if (ClientPacket[FieldPosition] = '{') and (ClientPacket[FieldPosition + 1] <> '{') then
        Inc(PacketPosition)
      else if (ClientPacket[FieldPosition] = '}') and (ClientPacket[FieldPosition + 1] <> '}') then
      begin
        EscapePosition := 1;
        if PacketPosition = 12 then
        begin
          PayloadLength := Pos(',', Field);
          if PayloadLength > 0 then
          begin
            Field[PayloadLength] := ' ';
            PayloadLength := Pos(',', Field);
            if PayloadLength > 0 then Delete(Field, PayloadLength, 255);
          end;
        end;
        while (Length(Field) > EscapePosition) and (not HangUp) do
        begin
          if Field[EscapePosition] = '\' then
            if Field[EscapePosition + 1] <> '\' then
            begin
              EscapedByte := Field[EscapePosition + 1] + Field[EscapePosition + 2];
              Delete(Field, EscapePosition, 3);
              Insert(Chr(HexValue(EscapedByte)), Field, EscapePosition);
            end
            else Delete(Field, EscapePosition, 1);
          Inc(EscapePosition);
        end;
        case PacketPosition of
          1: IemsiSession.RealName := trim(Field);
          2: IemsiSession.Handle := trim(Field);
          3: IemsiSession.Location := trim(Field);
          4: IemsiSession.DataPh := substitute(trim(Field), ' ', '-');
          5: IemsiSession.VoicePh := substitute(trim(Field), ' ', '-');
          6: IemsiSession.Password := allcaps(Field);
          7: IemsiSession.BirthDate := HexValue(Field);
          8: ;
          9: IemsiSession.Protocols := Field;
          10: IemsiSession.Capabilities := Field;
          11: IemsiSession.Requests := Field;
          12: IemsiSession.Software := trim(Field);
          13: ;
        end;
        Field := '';
      end
      else Field := Field + ClientPacket[FieldPosition];
      Inc(FieldPosition);
    end;
    clearparams;
    setparam(1, IemsiSession.RealName);
    setparam(2, IemsiSession.Handle);
    setparam(3, IemsiSession.Location);
    setparam(4, IemsiSession.DataPh);
    setparam(5, IemsiSession.VoicePh);
    setparam(6, IemsiSession.Software);
    lprintn($174);
    Received := IemsiSession.RealName + ';' + IemsiSession.Password + ';' + IemsiSession.DataPh + ';' + IemsiSession.VoicePh;
    Assign(SessionFile, ConfigDir + '\IEMSI.DAT');
    {$I+}
    Rewrite(SessionFile, 1);
    BlockWrite(SessionFile, IemsiSession, SizeOf(IemsiRec));
    BlockWrite(SessionFile, ClientPacket, ClientLength);
    Close(SessionFile);
    {$I-}
    Com_Flush_Rx;
  end
  else input('', Received, 60, 3, 5);
  while Pos('~', Received) > 0 do Delete(Received, Pos('~', Received), 1);
  Received := trim(Received);
  if not HangUp then
  begin
    if Pos(';', Received) > 0 then
    begin
      Password := allcaps(Copy(Received, Pos(';', Received) + 1, Length(Received)));
      Delete(Received, Pos(';', Received), Length(Received));
    end;
    if Received = '' then Position := -3
    else if allcaps(Received) = 'NEW' then
    begin
      Position := -1;
      Received := '';
      Password := '';
    end
    else
    begin
      Position := searchuser(Received, False);
      if Position = -1 then
      begin
        lprintn($176);
        Password := '';
      end;
    end;
    Name := Received;
    Reply := Password;
    Com_Flush_Rx;
  end;
end;

function finduser(var Name: String): LongInt;
var
  I: Word;
  Choice: Char;
  Entry: UserIdxRec;
  Query: String[36];
  Reserved: LongInt;
  Number: LongInt;
begin
  Name := trim(Name);
  Query := allcaps(Name);
  if not HangUp then
  begin
    if Name = '' then Number := -1
    else
    begin
      Number := searchuser(Name, False);
      if Number = -1 then
      begin
        nl;
        I := 1;
        OpenFile(UserNameIndex, $40, SizeOf(UserIdxRec));
        {$I+}
        while (I < FileSize(UserNameIndex) - 1) and (Number = -1) do
        begin
          Seek(UserNameIndex, I);
          Read(UserNameIndex, Entry);
          if (Pos(Query, Entry.Name) <> 0) and (Entry.Number <> -1) then
          begin
            clearparams;
            setparam(1, caps(Entry.Name));
            lprintn($6EF);
            lpromptn($6F0);
            onek(Choice, LangStr($6F1) + #13);
            if LangChar($6F1, 3) = Choice then Number := -2
            else if LangChar($6F1, 1) = Choice then
            begin
              Number := Entry.Number;
              Name := caps(Entry.Name);
            end
            else Number := -1;
          end;
          Inc(I);
        end;
        if Number = -2 then Number := -1;
        Close(UserNameIndex);
        {$I-}
      end;
    end;
    finduser := Number;
  end;
end;

procedure DeleteUserIdx(Name: String);
var
  Position: LongInt;
  Entry: UserIdxRec;
begin
  Position := searchuser(Name, True);
  if Position >= 0 then
  begin
    OpenFile(UserNameIndex, $42, SizeOf(UserIdxRec));
    {$I+}
    Seek(UserNameIndex, Position);
    Read(UserNameIndex, Entry);
    Entry.Number := -1;
    Seek(UserNameIndex, Position);
    Write(UserNameIndex, Entry);
    Close(UserNameIndex);
    {$I-}
  end;
end;

procedure DeleteUserID(UserID: LongInt);
var
  Position: LongInt;
  Entry: IDIdxRec;
begin
  Position := FindUserID(UserID, True);
  if Position >= 0 then
  begin
    OpenFile(UserIDIndex, $42, SizeOf(IDIdxRec));
    {$I+}
    Seek(UserIDIndex, Position);
    Read(UserIDIndex, Entry);
    Entry.Number := -1;
    Seek(UserIDIndex, Position);
    Write(UserIDIndex, Entry);
    Close(UserIDIndex);
    {$I-}
  end;
end;

procedure AddUserIdx(Name: String; UserNum: LongInt);
var
  Position: LongInt;
  Entry: UserIdxRec;
begin
  if Name <> '' then
  begin
    Name := allcaps(Name);
    Position := searchuser(Name, True);
    OpenFile(UserNameIndex, $42, SizeOf(UserIdxRec));
    {$I+}
    if Position < 0 then Position := FileSize(UserNameIndex);
    FillChar(Entry, SizeOf(Entry), 0);
    Entry.Name := Name;
    Entry.Number := UserNum;
    Seek(UserNameIndex, Position);
    Write(UserNameIndex, Entry);
    Close(UserNameIndex);
    {$I-}
  end;
end;

procedure AddUserID(UserID, UserNum: LongInt);
var
  Position: LongInt;
  Entry: IDIdxRec;
begin
  Position := FindUserID(UserID, True);
  OpenFile(UserIDIndex, $42, SizeOf(IDIdxRec));
  {$I+}
  if Position < 0 then Position := FileSize(UserIDIndex);
  FillChar(Entry, SizeOf(Entry), 0);
  Entry.UserID := UserID;
  Entry.Number := UserNum;
  Seek(UserIDIndex, Position);
  Write(UserIDIndex, Entry);
  Close(UserIDIndex);
  {$I-}
end;

procedure NextUserID(var UserID: LongInt);
var
  I, NextID: LongInt;
  Entry: IDIdxRec;
begin
  I := 0;
  NextID := -1;
  FillChar(msgbuf^, SizeOf(MsgTextBuffer), 0);
  OpenFile(UserIDIndex, $12, SizeOf(IDIdxRec));
  {$I+}
  if FileSize(UserIDIndex) <= 1 then NextID := 1
  else
  begin
    Seek(UserIDIndex, 1);
    while not Eof(UserIDIndex) do
    begin
      Read(UserIDIndex, Entry);
      if Entry.Number <> -1 then msgbuf^[Entry.UserID] := #1;
    end;
    for I := 1 to 65535 do
      if msgbuf^[I] = #0 then Break;
    NextID := I;
  end;
  Close(UserIDIndex);
  {$I-}
  UserID := NextID;
end;

procedure NextQWKNumber(var Number: LongInt);
var
  MaxNumber: LongInt;
  IndexFile: file of QWKIdxRec;
  Entry: QWKIdxRec;
begin
  MaxNumber := 0;
  Assign(IndexFile, Config.DataPath + 'QWK.IDX');
  OpenFile(IndexFile, $42, SizeOf(QWKIdxRec));
  {$I+}
  if FileSize(IndexFile) <= 1 then MaxNumber := 1
  else
  begin
    Read(IndexFile, Entry);
    if Entry.AreaNum <> 1 then Seek(IndexFile, Entry.AreaNum - 1);
    while not Eof(IndexFile) do
    begin
      Read(IndexFile, Entry);
      if Entry.AreaNum > MaxNumber then MaxNumber := Entry.AreaNum;
    end;
    MaxNumber := MaxNumber + 1;
  end;
  Close(IndexFile);
  {$I-}
  Number := MaxNumber;
end;

function checknodemsg(Node: LongInt): Boolean;
var
  NodeReceiptFile: file of ShortMsgRec;
  Receipt: ShortMsgRec;
  Reserved: LongInt;
  Recycle, Received: Boolean;

  procedure ShowReceipt(Prompt: Word);
  begin
    sprint(LangStr(Prompt) + Receipt.Msg);
    Received := True;
  end;

begin
  checknodemsg := False;
  Received := False;
  if Config.MultiNode then
  begin
    Assign(NodeReceiptFile, Config.DataPath + 'INODE' + cstrl(Node) + '.DAT');
    OpenFile(NodeReceiptFile, $12, SizeOf(ShortMsgRec));
    if IOResult = 2 then Exit;
    Recycle := False;
    {$I+}
    while not Eof(NodeReceiptFile) do
    begin
      Read(NodeReceiptFile, Receipt);
      if Receipt.UserID > 0 then
        case Receipt.MsgID of
          0:
            if useron and (ThisUser.UserID = Receipt.UserID) then ShowReceipt($78B);
          1:
            if useron and (ThisUser.UserID = Receipt.UserID) then ShowReceipt($78C)
            else ssm(Receipt.UserID, Receipt.Msg);
          2: AdjustUser(Receipt.UserID, Receipt.Msg);
          3: Recycle := True;
        end;
    end;
    Seek(NodeReceiptFile, 0);
    Truncate(NodeReceiptFile);
    Close(NodeReceiptFile);
    {$I-}
    lastnodechk := ltime;
    if Recycle then
    begin
      Received := True;
      lprintn($78A);
      sl1('* * Node recycled * *' + '');
      HangUp := True;
    end;
  end;
  lastnodechk := ltime;
  checknodemsg := Received;
end;

procedure ssmnode(Node, UserId: LongInt; Mode: Byte; Msg: astr);
var
  NodeReceiptFile: file of ShortMsgRec;
  Receipt: ShortMsgRec;
  OnlineNode: NodesRec;
  Number: Integer;
begin
  if Config.MultiNode then
  begin
    FillChar(Receipt, SizeOf(Receipt), 0);
    Receipt.Msg := mci(Msg);
    Receipt.MsgID := Mode;
    Receipt.UserID := UserID;
    OpenFile(NodeFile, $40, SizeOf(NodesRec));
    {$I+}
    while not Eof(NodeFile) do
    begin
      Read(NodeFile, OnlineNode);
      Number := FilePos(NodeFile);
      if ((Node = 0) and (NodeNumber <> Number)) or (Number = Node) then
        if OnlineNode.UserID > 0 then
        begin
          if Receipt.UserID = 0 then Receipt.UserID := OnlineNode.UserID;
          Assign(NodeReceiptFile, Config.DataPath + 'INODE' + cstrl(Number) + '.DAT');
          OpenFile(NodeReceiptFile, $12, SizeOf(ShortMsgRec));
          case IOResult of
            0:
              begin
                Seek(NodeReceiptFile, FileSize(NodeReceiptFile));
                Write(NodeReceiptFile, Receipt);
                Close(NodeReceiptFile);
              end;
            2:
              begin
                Rewrite(NodeReceiptFile);
                Write(NodeReceiptFile, Receipt);
                Close(NodeReceiptFile);
              end;
          end;
        end;
    end;
    Close(NodeFile);
    {$I-}
  end;
end;

procedure ssm(UserID: LongInt; S: astr);
var
  Receipt: ShortMsgRec;
  Reserved: Word;
  Node: Integer;
begin
  if NodeNumber > 0 then Node := onnode(UserID)
  else Node := 0;
  if Node > 0 then ssmnode(Node, UserID, 1, S)
  else
  begin
    OpenFile(ShortMsgFile, $11, SizeOf(ShortMsgRec));
    {$I+}
    Seek(ShortMsgFile, FileSize(ShortMsgFile));
    FillChar(Receipt, SizeOf(Receipt), 0);
    Receipt.UserID := UserID;
    Receipt.Msg := mci(S);
    Write(ShortMsgFile, Receipt);
    Close(ShortMsgFile);
    {$I-}
  end;
end;

procedure rsm(Show: Boolean);
var
  Receipt: ShortMsgRec;
  Index: Integer;
  Shown: Boolean;
begin
  Shown := False;
  OpenFile(ShortMsgFile, $42, SizeOf(ShortMsgRec));
  Index := 0;
  {$I+}
  while not Eof(ShortMsgFile) do
  begin
    Seek(ShortMsgFile, Index);
    Read(ShortMsgFile, Receipt);
    if Receipt.UserID = ThisUser.UserID then
    begin
      if (not Shown) and Show then
      begin
        lprintn($177);
        Shown := True;
      end;
      if Show then sprint('`07' + Receipt.Msg);
      Receipt.UserID := 0;
      Seek(ShortMsgFile, Index);
      Write(ShortMsgFile, Receipt);
    end;
    Inc(Index);
  end;
  Close(ShortMsgFile);
  {$I-}
end;

procedure sendmsguser(First, Second: String);
var
  UserNum: LongInt;
  User: UserRec;
begin
  UserNum := searchuser(First, False);
  if UserNum >= 0 then
  begin
    OpenFile(UserFile, $40, SizeOf(UserRec));
    {$I+}
    Seek(UserFile, UserNum);
    Read(UserFile, User);
    Close(UserFile);
    {$I-}
    ssm(User.UserID, Second);
  end;
end;

function PackDelta(A, B, C, D, E, F, G: LongInt): String;
var
  Data: String;
  I: Integer;
  Value: ^LongInt;
begin
  for I := 1 to 7 do
  begin
    Value := @Data[(I - 1) * SizeOf(LongInt) + 1];
    case I of
      1: Value^ := A;
      2: Value^ := B;
      3: Value^ := C;
      4: Value^ := D;
      5: Value^ := E;
      6: Value^ := F;
      7: Value^ := G;
      8: Value^ := ltime;
    end;
  end;
  Data[0] := #28;
  PackDelta := Data;
end;

procedure ApplyDelta(Delta: String; var User: UserRec);
var
  I: Integer;
  Value: ^LongInt;
begin
  for I := 1 to 7 do
  begin
    Value := @Delta[(I - 1) * SizeOf(LongInt) + 1];
    case I of
      1: Inc(User.TimeBank, Value^);
      2: ;
      3: if ((Value^ < 0) and (User.Uploads > 0)) or
            ((Value^ > 0) and (User.Uploads < 65535)) then Inc(User.Uploads, Value^);
      4: if ((Value^ < 0) and (User.Downloads > 0)) or
            ((Value^ > 0) and (User.Downloads < 65535)) then Inc(User.Downloads, Value^);
      5:
        begin
          Inc(User.UK, Value^);
          if User.UK < 0 then User.UK := 0;
        end;
      6:
        begin
          Inc(User.DK, Value^);
          if User.DK < 0 then User.DK := 0;
        end;
      7: Inc(User.FilePoints, Value^);
    end;
  end;
end;

procedure AdjustUser(UserID: LongInt; Delta: String);
var
  Node: Integer;
  Number: LongInt;
  User: UserRec;
begin
  if UserID = ThisUser.UserID then ApplyDelta(Delta, ThisUser)
  else
  begin
    if NodeNumber > 0 then Node := onnode(UserID)
    else Node := 0;
    if Node > 0 then ssmnode(Node, UserID, 2, Delta)
    else
    begin
      Number := FindUserID(UserID, False);
      if Number >= 0 then
      begin
        OpenFile(UserFile, $42, SizeOf(UserRec));
        {$I+}
        Seek(UserFile, Number);
        Read(UserFile, User);
        ApplyDelta(Delta, User);
        Seek(UserFile, Number);
        Write(UserFile, User);
        Close(UserFile);
        {$I-}
      end;
    end;
  end;
end;

end.
