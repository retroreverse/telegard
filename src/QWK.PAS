{ QWK mail packet assembly and exchange. }
unit QWK;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;
procedure qwkconfig(var User: UserRec; S: astr);
procedure sendqwk;
procedure recieverep;

function PackIndexNumber(Value: LongInt): LongInt;

function ResolveReplyArea(AreaID: Integer): Integer;
procedure RestorePointers(FileName: String);

var
  QWKIndexFile: file of QWKIdxRec;  { File of QWKIdxRec records }
  QWKReserve: array[1..12] of Byte;  { QWK reserve table }

implementation

uses
  SYSOP21, ArcView, Common3, CUser, Doors, DosFile, File1, FileCopy,
  Logon2, Mail3, MailWrit, MsgBase, MsgCtrl, ProtList, TimeJunk;

{ Pack index number and update Negative. }
function PackIndexNumber(Value: LongInt): LongInt;
var
  Negative: Boolean;  { Negative flag for PackIndexNumber }
  Exponent: LongInt;  { Exponent for PackIndexNumber }
begin
  if Value = 0 then PackIndexNumber := 0
  else
  begin
    if Value < 0 then
    begin
      Negative := True;
      Value := Abs(Value);
    end
    else Negative := False;
    Exponent := 152;
    if Value < $007FFFFF then
      while (Value and $00800000) = 0 do
      begin
        Value := Value shl 1;
        Dec(Exponent);
      end
    else
      while (Value and $FF000000) <> 0 do
      begin
        Value := Value shr 1;
        Inc(Exponent);
      end;
    Value := Value and $007FFFFF;
    if Negative then Value := Value or $00800000;
    PackIndexNumber := Value + (Exponent shl 24);
  end;
end;


{ Send QWK using SESSION.TXT and QWKSTART.TBL. }
procedure sendqwk;
type
  XtiRec = record
    Flags, Reserved: Byte;  { +0x00 Flags and reserved in XtiRec }
  end;
var
  Msg, Area, ReadableAreas, SavedArea: Integer;  { Message, area, readable areas and saved area for sendqwk }
  AreaHigh, AreaMessages, AreaPersonal, PacketMessages, TotalMessages,  { Area high, area messages, area personal, packet messages and total messages for sendqwk }
    TotalPersonal, FirstNew, Started, Progress, ScannedAreas, LastProgress: LongInt;  { Total personal through last progress for sendqwk }
  ArchiveType: Byte;  { Archive type from arctype }
  Key: Char;  { Key for sendqwk }
  Command, ArchiveName: String;  { Command and archive name for sendqwk }
  Reserved: array[1..60] of Byte;  { Reserved storage }
  PacketFile, Messages: File;  { Binary file handle for sendqwk }
  Index: file of QNdxRec;  { File opened using ConfigDir }
  StartTable: file of LongInt;  { File opened using ConfigDir }
  ExtraIndex: file of XtiRec;  { File opened using ConfigDir }
  Control: Text;  { File opened using ConfigDir }
  IndexEntry: QNdxRec;  { Data written to Index }
  ExtraFlags: XtiRec;  { Data written to ExtraIndex }
  SavedScanLoad, Ok, Finished: Boolean;  { Saved scan load, ok and finished flag for sendqwk }
  SavedPause: Byte;  { Saved pause for sendqwk }
  SessionLog: Text;  { File opened using ConfigDir }
  Pointers: file of QPtrRec;  { File opened using ConfigDir }
  PointerEntry: QPtrRec;  { Data written to Pointers }

  { Update pausemode and ScanAreaLoad for sendqwk. }
  procedure FinishPacket(S: String);
  begin
    lprint(S);
    purgedir(ConfigDir + '\MAIL\', '*.*');
    initbrd(SavedArea);
    pausemode := SavedPause;
    ScanAreaLoad := SavedScanLoad;
    qwkscan := False;
  end;

  { Update Source for sendqwk. }
  procedure IncludeText(Name, Destination: String);
  var
    Copied, NoSpace: Boolean;  { Copied and no space flag for IncludeText }
    Source: String;  { Source for IncludeText }
  begin
    if Name <> '' then
    begin
      if CurLanguage.TextPath <> '' then
      begin
        if exist(CurLanguage.TextPath + Name) then
          Source := CurLanguage.TextPath + Name
        else if CurLanguage.CheckText then Source := Config.TextPath + Name;
      end
      else Source := Config.TextPath + Name;
      if not exist(Source) then Source := ConfigDir + '\' + Name;
      if exist(Source) then CopyFile(Copied, NoSpace, False, Source, Destination + Name);
    end;
  end;

  { Write message and update HeaderPosition. }
  procedure WriteMessage(Msg, Conference: Integer);
  var
    Position, Blocks: LongInt;  { Position and blocks for WriteMessage }
    Header: QDatRec;  { Data written to Messages }
    Line: String;  { Data written to Messages }
    HeaderPosition, EndPosition: LongInt;  { Header position and end position for WriteMessage }

    { Update Padded for WriteMessage. }
    procedure PadField(S: String; var Field; Width: Integer);
    var
      Padded: String;  { Padded from mln }
    begin
      Padded := mln(S, Width);
      Move(Padded[1], Field, Width);
    end;

  begin
    HeaderPosition := FilePos(Messages);
    FillChar(Header, SizeOf(Header), ' ');
    if CurrentMsgArea.MBPost = mPublic then Header.Status := ' '
    else Header.Status := '+';
    PadField(cstrl(Msg), Header.Number, 7);
    PadField(FormatTimeStamp('%m-%d-%y', mheader^.Date), Header.Date, 8);
    PadField(FormatTimeStamp('%h:%n', mheader^.Date), Header.Time, 8);
    Line := getsubfield(3, PJamBuffer(mheader));
    if Line = '' then Line := 'All';
    PadField(allcaps(Line), Header.MsgTo, 25);
    Line := getsubfield(2, PJamBuffer(mheader));
    PadField(allcaps(Line), Header.MsgFrom, 25);
    PadField(getsubfield(6, PJamBuffer(mheader)), Header.Subject, 25);
    Header.Reference[1] := '0';
    Header.Active := 225;
    Header.AreaNum := Conference;
    BlockWrite(Messages, Header, SizeOf(Header));
    loadmhead1(Msg);
    Position := 1;
    Blocks := 1;
    Line := '';
    while (Position <= msglen) and (Position <= 65535) do
    begin
      Key := msgbuf^[Position];
      Inc(Position);
      if (Key <> #10) and (Key <> #0) then
      begin
        if Key = #13 then
        begin
          Key := #227;
          if iskludge(Line) then Line := ''
          else Line := Line + Key;
        end
        else Line := Line + Key;
        if Length(Line) = 128 then
        begin
          BlockWrite(Messages, Line[1], 128);
          Line := '';
          Inc(Blocks);
        end;
      end;
    end;
    if Line <> '' then
    begin
      Line := mln(Line, 128);
      BlockWrite(Messages, Line[1], 128);
      Inc(Blocks);
    end;
    EndPosition := FilePos(Messages);
    Seek(Messages, HeaderPosition);
    PadField(cstrl(Blocks), Header.Blocks, 6);
    BlockWrite(Messages, Header, SizeOf(Header));
    Seek(Messages, EndPosition);
  end;

  { Show progress using Append. }
  procedure ShowProgress(S: String);
  begin
    sprompt(S);
    if ThisUser.QWKSession then
    begin
      Append(SessionLog);
      Write(SessionLog, StripColor(S));
      Close(SessionLog);
    end;
  end;

  { Show status using lprint. }
  procedure ShowStatus(S: String);
  begin
    lprint(S);
    if ThisUser.QWKSession then
    begin
      Append(SessionLog);
      WriteLn(SessionLog, StripColor(mci(S)));
      Close(SessionLog);
    end;
  end;

  { Return Preference. }
  function IncludeFile(Preference: Boolean; Policy: Byte): Boolean;
  begin
    case Policy of
      0: IncludeFile := Preference;
      1: IncludeFile := True;
      2: IncludeFile := False;
    end;
  end;

begin
  SavedScanLoad := ScanAreaLoad;
  ScanAreaLoad := True;
  qwkscan := True;
  SavedArea := board;
  ScannedAreas := 0;
  PacketMessages := 0;
  TotalMessages := 0;
  TotalPersonal := 0;
  SavedPause := pausemode;
  pausemode := 0;
  lprintn(1558);
  if ThisUser.QWKSession then
  begin
    Assign(SessionLog, ConfigDir + '\MAIL\SESSION.TXT');
    Rewrite(SessionLog);
    Close(SessionLog);
  end;
  Assign(StartTable, ConfigDir + '\QWKSTART.TBL');
  Rewrite(StartTable);
  if IOResult <> 0 then
  begin
    FinishPacket(LangStr(1550) + LangStr(1557));
    Exit;
  end;
  ShowStatus(LangStr(1559));
  ShowStatus(LangStr(1560));
  ShowStatus(LangStr(1561));
  ShowStatus(LangStr(1562));
  abort := False;
  Area := 0;
  ReadableAreas := 0;
  clearparams;
  while (Area < numboards) and (not abort) and (not HangUp) do
  begin
    loadboard(Area);
    FirstNew := -1;
    if aacs(CurrentMsgArea.ReadACS) then
    begin
      initbrd(Area);
      Inc(ReadableAreas);
      if (CurrentMsgArea.ScanType = 2) or MsgScanFlags.ReadAll then
      begin
        AreaHigh := himsg;
        sprompt('`09-');
        AreaMessages := 0;
        AreaPersonal := 0;
        for Msg := Integer(lomsg) to Integer(himsg) do
          if Msg > mlastread then
          begin
            sprompt(#8 + Copy('\|/-', (Msg div 10) mod 4 + 1, 1));
            loadmhead(Msg);
            if (curmsg > -1) and not (31 in mheader^.Attr) then
            begin
              if fromyou then Ok := ThisUser.QWKFromYou
              else
              begin
                Ok := True;
                if ((CurrentMsgArea.MBType = mNetmail) or (CurrentMsgArea.MBPost = mPrivate) or
                    (2 in mheader^.Attr)) and (not toyou) then Ok := False;
              end;
              if Ok then
              begin
                Inc(AreaMessages);
                if toyou then Inc(AreaPersonal);
                if FirstNew = -1 then FirstNew := Msg;
              end;
            end;
          end;
        sprompt(#8);
        setparam(1, cstrl(AreaMessages));
        setparam(2, cstrl(AreaPersonal));
        if aacs(CurrentMsgArea.NetACS) then ShowStatus(LangStr(1563))
        else ShowStatus(LangStr(1564));
        PacketMessages := PacketMessages + AreaHigh;
        TotalMessages := TotalMessages + AreaMessages;
        TotalPersonal := TotalPersonal + AreaPersonal;
        Inc(ScannedAreas);
      end;
      wkey;
    end;
    Write(StartTable, FirstNew);
    Inc(Area);
  end;
  Close(StartTable);
  loadboard(SavedArea);
  if (not abort) and (not HangUp) then
  begin
    setparam(1, cstrl(TotalMessages));
    setparam(2, cstrl(TotalPersonal));
    ShowStatus(LangStr(1565));
    ShowStatus(LangStr(1566));
    if TotalMessages = 0 then
    begin
      Ok := not PackQWKAtStartup;
      if not Ok then lprint(LangStr($60D) + LangStr($615))
      else Ok := pynq(LangStr(1568), False);
    end
    else
    begin
      if not ThisUser.QWKFromYou then ShowStatus(LangStr($61F));
      Ok := PackQWKAtStartup;
      if not Ok then Ok := pynq(LangStr($621), True);
    end;
    if not Ok then purgedir(ConfigDir + '\MAIL\', '*.*')
    else
    begin
      nl;
      ShowProgress(LangStr(1570));
      sprompt('0% ');
      Assign(Control, ConfigDir + '\MAIL\CONTROL.DAT');
      Rewrite(Control);
      if IOResult <> 0 then
      begin
        FinishPacket(LangStr(1554) + LangStr(1557));
        Exit;
      end;
      WriteLn(Control, StripColor(Config.BBSName));
      WriteLn(Control, Config.BBSLocation);
      WriteLn(Control, Config.BBSPhone);
      WriteLn(Control, Config.SysOpName + ', SysOp');
      WriteLn(Control, '0,' + Config.QWKPktName);
      WriteLn(Control, FormatTimeStamp('%m-%d-%Y,%h:%n:%s', COMMON.ltime));
      WriteLn(Control, allcaps(ThisUser.Name));
      WriteLn(Control);
      WriteLn(Control, '0');
      WriteLn(Control, TotalMessages);
      WriteLn(Control, ReadableAreas - 1);
      for Msg := 0 to Integer(numboards - 1) do
      begin
        loadboard(Msg);
        if Msg = board then
        if aacs(CurrentMsgArea.ReadACS) then
        begin
          WriteLn(Control, CurrentMsgArea.QWKIndex);
          WriteLn(Control, StripColor(CurrentMsgArea.Name));
        end;
      end;
      WriteLn(Control, Config.QWKWelcomeFile);
      WriteLn(Control, Config.QWKNewsFile);
      WriteLn(Control, Config.QWKGoodbyeFile);
      if Config.QWKExtCtrl then
      begin
        WriteLn(Control, '0');
        WriteLn(Control, '25');
        WriteLn(Control, allcaps(ThisUser.Name));
        WriteLn(Control, '');
        WriteLn(Control, ThisUser.Location);
        WriteLn(Control, ThisUser.DataPh);
        WriteLn(Control, ThisUser.VoicePh);
        WriteLn(Control, ThisUser.SL);
        WriteLn(Control, ThisUser.ExpireDate);
        WriteLn(Control, FormatTimeStamp('%m/%d/%y', ThisUser.LastDate));
        WriteLn(Control, FormatTimeStamp('%h:%n', ThisUser.LastDate));
        WriteLn(Control, ThisUser.totalcalls);
        WriteLn(Control, SavedArea);
        WriteLn(Control, ThisUser.dk);
        WriteLn(Control, ThisUser.downloads);
        WriteLn(Control, ThisUser.uk);
        WriteLn(Control, ThisUser.uploads);
        WriteLn(Control, Config.TimeAllow[ThisUser.SL]);
        WriteLn(Control, nsl div 60);
        WriteLn(Control, COMMON.ltime - timeon div 60);
        WriteLn(Control, Config.DailyKRatio[ThisUser.SL]);
        WriteLn(Control, Config.DailyKRatio[ThisUser.SL] - ThisUser.todaydk);
        WriteLn(Control, ThisUser.todaydk);
        WriteLn(Control, FormatTimeStamp('%h:%n', COMMON.ltime));
        WriteLn(Control, Common.Date);
        WriteLn(Control, NetworkSettings.origin);
        WriteLn(Control, '0');
      end;
      Close(Control);
      Assign(Control, ConfigDir + '\MAIL\DOOR.ID');
      Rewrite(Control);
      if IOResult <> 0 then
      begin
        FinishPacket(LangStr(1553) + LangStr(1557));
        Exit;
      end;
      WriteLn(Control, 'DOOR = Telegard');
      WriteLn(Control, 'VERSION = ' + BBSVersionText);
      WriteLn(Control, 'SYSTEM = Telegard ' + BBSVersionText);
      WriteLn(Control, 'CONTROLNAME = TELEGARD');
      WriteLn(Control, 'CONTROLTYPE = ADD <area>');
      WriteLn(Control, 'CONTROLTYPE = DROP <area>');
      WriteLn(Control, 'CONTROLTYPE = RESET <area> <message>');
      WriteLn(Control, 'MIXEDCASE = YES');
      WriteLn(Control, 'FIDOTAG = YES');
      Close(Control);
      if ThisUser.QWKBWCtrl then
      begin
        Assign(ExtraIndex, ConfigDir + '\MAIL\' + Config.QWKPktName + '.XTI');
        Rewrite(ExtraIndex);
        if IOResult <> 0 then
        begin
          FinishPacket(LangStr(1552) + LangStr(1557));
          Exit;
        end;
      end;
      Started := COMMON.ltime;
      Assign(Messages, ConfigDir + '\MAIL\MESSAGES.DAT');
      Rewrite(Messages, 1);
      if IOResult <> 0 then
      begin
        FinishPacket(LangStr(1556) + LangStr(1557));
        Exit;
      end;
      Command := mln(
        'Produced by Qmail...Copyright (c) 1987 by Sparkware.  All Rights Reserved', 128);
      BlockWrite(Messages, Command[1], 128);
      PacketMessages := 0;
      LastProgress := 0;
      Assign(Pointers, ConfigDir + '\' + Config.QWKPktName + '.QPT');
      Rewrite(Pointers);
      if IOResult <> 0 then
      begin
        Close(Messages);
        FinishPacket(LangStr(1555) + LangStr(1557));
        Exit;
      end;
      OpenFile(StartTable, 66, SizeOf(LongInt));
      for Area := 0 to Integer(numboards - 1) do
      begin
        Seek(StartTable, Area);
        Read(StartTable, FirstNew);
        if FirstNew >= 0 then
        begin
          initbrd(Area);
          Assign(Index, ConfigDir + '\MAIL\' + zeropad(CurrentMsgArea.QWKIndex, 3) + '.NDX');
          Rewrite(Index);
          if IOResult <> 0 then
          begin
            Close(Pointers);
            Close(Messages);
            Close(StartTable);
            FinishPacket(LangStr(1551) + LangStr(1557));
            Exit;
          end;
          AreaMessages := 0;
          for Msg := Integer(FirstNew) to Integer(himsg) do
          begin
            loadmhead(Msg);
            if not (31 in mheader^.Attr) and ((curmsg > -1) and isnew(Msg)) then
            begin
              if fromyou then Ok := ThisUser.QWKFromYou
              else
              begin
                Ok := True;
                if ((CurrentMsgArea.MBType = mNetmail) or (CurrentMsgArea.MBPost = mPrivate) or
                    (2 in mheader^.Attr)) and (not toyou) then Ok := False;
              end;
              if Ok then
              begin
                Inc(AreaMessages);
                Inc(PacketMessages);
                Progress := PacketMessages * 100 div TotalMessages;
                if Progress > 99 then Progress := 99;
                if Progress <> LastProgress then
                begin
                  sprompt(#8#8#8 + zeropad(Progress, 2) + '%');
                  LastProgress := Progress;
                end;
                if ThisUser.QWKBWCtrl then FillChar(ExtraFlags, SizeOf(ExtraFlags), 0);
                if toyou then
                begin
                  Inc(AreaPersonal);
                  if ThisUser.QWKBWCtrl then ExtraFlags.Flags := 4;
                end;
                IndexEntry.RecNum := PackIndexNumber(FilePos(Messages) div 128 + 1);
                IndexEntry.AreaNum := CurrentMsgArea.QWKIndex;
                Write(Index, IndexEntry);
                if ThisUser.QWKBWCtrl then Write(ExtraIndex, ExtraFlags);
                WriteMessage(Msg, CurrentMsgArea.QWKIndex);
              end;
            end;
          end;
          PointerEntry.AreaNum := CurrentMsgArea.QWKIndex;
          PointerEntry.LastRead := himsg;
          Write(Pointers, PointerEntry);
          Close(Index);
          if AreaMessages = 0 then Erase(Index);
        end;
      end;
      sprompt(#8#8#8);
      ShowStatus(LangStr(1571));
      Close(Messages);
      Close(Pointers);
      Close(StartTable);
      if ThisUser.QWKBWCtrl then Close(ExtraIndex);
      initbrd(SavedArea);
      ShowStatus(LangStr(1573));
      if IncludeFile(ThisUser.QWKWelcome, Config.QWKWelcome) then
        IncludeText(Config.QWKWelcomeFile, ConfigDir + '\MAIL\');
      if IncludeFile(ThisUser.QWKNews, Config.QWKNews) then
      begin
        if Config.QWKNewsGen <> '' then
        begin
          ShowStatus(LangStr(1574));
          Command := expandcmd(Config.QWKNewsGen);
          shelldos(False, Config.SwapOnDoor, Command, '', 'Creating news listing . . .', Msg);
        end;
        IncludeText(Config.QWKNewsFile, ConfigDir + '\MAIL\');
      end;
      if IncludeFile(ThisUser.QWKGoodbye, Config.QWKGoodbye) then
        IncludeText(Config.QWKGoodbyeFile, ConfigDir + '\MAIL\');
      if IncludeFile(ThisUser.QWKNewFiles, Config.QWKNewFiles) then
      begin
        if Config.QWKFilesGen <> '' then
        begin
          ShowStatus(LangStr(1575));
          Command := expandcmd(Config.QWKFilesGen);
          shelldos(False, Config.SwapOnDoor, Command, '', 'Creating new files listing . . .', Msg);
        end;
        IncludeText('NEWFILES.DAT', ConfigDir + '\MAIL\');
      end;
      if ThisUser.QWKPointer then IncludeText(Config.QWKPktName + '.QPT', ConfigDir + '\MAIL\');
      nl;
      ShowStatus(LangStr(1576));
      ArchiveName := Config.QWKPktName + '.QWK';
      if (spd = 'KB') or PackQWKAtStartup then
      begin
        ArchiveName := Config.QWKLocalDLPath + ArchiveName;
        if exist(ArchiveName) then
        begin
          Progress := 1;
          repeat
            ArchiveName := Copy(ArchiveName, 1, Length(ArchiveName) - Length(cstrl(Progress))) +
              cstrl(Progress);
            Inc(Progress);
          until not exist(ArchiveName);
        end
        else ArchiveName := ArchiveName;
        lprintn(1579);
      end
      else ArchiveName := ConfigDir + '\' + ArchiveName;
      kill(ArchiveName);
      ArchiveType := arctype(ThisUser.QWKArc);
      if ArchiveType = 0 then
      begin
        lprint(LangStr(1578) + LangStr(1557));
        purgedir(ConfigDir + '\MAIL\', '*.*');
      end
      else
      begin
        arccomp(Ok, ArchiveType, ArchiveName, ConfigDir + '\MAIL\*.*');
        if Ok then
        begin
          Assign(PacketFile, ArchiveName);
          OpenFile(PacketFile, 64, 1);
          if IOResult = 0 then
          begin
            Progress := FileSize(PacketFile);
            Close(PacketFile);
          end
          else Ok := False;
        end;
        if Ok then
        begin
          nl;
          if (spd <> 'KB') and (not PackQWKAtStartup) then
            repeat
              Finished := True;
              lprint(LangStr(1580) + Config.QWKPktName + '.QWK');
              lprint(LangStr(1581) + FormatNumber(PacketMessages, 0) + ' ' +
                aonoff(PacketMessages = 1, LangStr(95), LangStr(96)));
              lprint(LangStr(1582) + FormatNumber(Progress, 0) + ' ' +
                aonoff(Progress = 1, LangStr(86), LangStr(87)));
              nl;
              lpromptn(1583);
              onek(Key, LangStr(1584) + #13);
              if (Key = #13) or (Key = LangChar($630, 1)) then
                send1(ConfigDir + '\', Config.QWKPktName + '.QWK', Progress, 0,
                  True, False, ThisUser.DefProtocol, Ok)
              else if Key = LangChar(1584, 2) then
              begin
                cstuff(25, 2, False, ThisUser, CurrentUserNum);
                Finished := False;
              end
              else if Key = LangChar(1584, 3) then Ok := pynq(LangStr(1525), False);
              nl;
            until Finished or HangUp
          else
          begin
            Ok := PackQWKAtStartup;
            if not Ok then Ok := pynq(LangStr($5F5), False)
            else Ok := resetqwk;
          end;
          if Ok then RestorePointers(ConfigDir + '\' + Config.QWKPktName + '.QPT');
        end
        else lprintn(1577);
      end;
    end;
  end
  else
  begin
    lprint(LangStr(1572) + LangStr(1557));
    purgedir(ConfigDir + '\MAIL\', '*.*');
  end;
  kill(ConfigDir + '\' + Config.QWKPktName + '.QPT');
  kill(ConfigDir + '\QWKSTART.TBL');
  pausemode := SavedPause;
  qwkscan := False;
  ScanAreaLoad := SavedScanLoad;
  initbrd(SavedArea);
end;


{ Return Area after calling loadboard. }
function ResolveReplyArea(AreaID: Integer): Integer;
var
  Area: LongInt;  { Area from FindAreaIdx }
  Tag: String;  { Tag from QWKAreaName }
begin
  Tag := QWKAreaName(AreaID);
  if Tag = '' then Area := -1
  else Area := FindAreaIdx(Tag, True, False);
  if Area <> -1 then
  begin
    loadboard(Area);
    if aacs(CurrentMsgArea.PostACS) and aacs(CurrentMsgArea.ReadACS) then
      initbrd(Area)
    else Area := -1;
  end;
  ResolveReplyArea := Area;
end;

{ Restore pointers and update SavedArea. }
procedure RestorePointers(FileName: String);
var
  F: file of QPtrRec;  { File opened using FileName }
  Entry: QPtrRec;  { Data read from F }
  SavedArea, I, Last: Integer;  { Saved area, i and last for RestorePointers }
begin
  lprompt(LangStr(1526) + '  0%');
  SavedArea := board;
  Assign(F, FileName);
  OpenFile(F, 16, SizeOf(QPtrRec));
  if IOResult = 0 then
  begin
    Last := FileSize(F) - 1;
    for I := 0 to Last do
    begin
      if Last >= 1 then sprompt(#8#8#8#8 + mnr(Round(I / Last * 100), 3) + '%');
      Read(F, Entry);
      if ResolveReplyArea(Entry.AreaNum) > -1 then
      begin
        mlastread := Entry.LastRead;
        savezscanr;
      end;
    end;
    Close(F);
  end;
  lprint(#8#8#8#8 + LangStr(16));
  initbrd(SavedArea);
end;

{ Access QWK.IDX and OFFLINE.QWK. }
procedure recieverep;
var
  HeaderRead, BodyRead, SavedArea, Area, Blocks, ReplyNumber: Integer;  { Header read through reply number for recieverep }
  TransferTime: LongInt;  { Transfer time for recieverep }
  PacketID, ProtocolList, ReplyArchive, MessageFile: String;  { Packet ID, protocol list, reply archive and message file for recieverep }
  Recipient, Sender, Subject: String[25];  { Recipient, sender and subject for recieverep }
  SavedScanLoad, Done: Boolean;  { Saved scan load and done flag for recieverep }
  SavedPause, ArchiveType: Byte;  { Saved pause and archive type for recieverep }
  TransferProtocol: Char;  { Transfer protocol for recieverep }
  Replies: File;  { File opened using MessageFile }
  Header: QDatRec;  { Data read from Replies }

  { Update pausemode and ScanAreaLoad for recieverep. }
  procedure FinishImport(S: String);
  begin
    lprint(S);
    purgedir(ConfigDir + '\MAIL\', '*.*');
    initbrd(SavedArea);
    pausemode := SavedPause;
    ScanAreaLoad := SavedScanLoad;
    qwkscan := False;
  end;

  { Return the result of rtrim. }
  function ReadField(var Field; Width: Byte): String;
  var
    S: String;
  begin
    Move(Field, S[1], Width);
    S[0] := Chr(Width);
    ReadField := rtrim(S);
  end;

  { Decrease the counter for recieverep. }
  procedure NormalizeText;
  var
    I, J: Integer;
    S: String;
    Found: Boolean;  { Indicates a matching entry }
  begin
    for I := 1 to Integer(msglen) do
      if msgbuf^[I] = #227 then msgbuf^[I] := #13;
    Dec(I);
    while (I > 0) and ((msgbuf^[I] = ' ') or (msgbuf^[I] = #13)) do
    begin
      Dec(msglen);
      Dec(I);
    end;
    I := msglen - 4;
    Found := False;
    while (I > 0) and (not Found) do
    begin
      S := ReadField(msgbuf^[I], 5);
      if (S = #13'---'#13) or (S = #13'--- ') then
      begin
        for J := 1 to 3 do msgbuf^[I + J] := '.';
        Found := True;
      end
      else Dec(I);
    end;
  end;

  { Apply offline commands using OFFLINE.QWK. }
  procedure ApplyOfflineCommands;
  var
    Command, Argument: String[20];  { Command and argument for ApplyOfflineCommands }
    Line: String;  { Line from rtrim }
    AreaOrPointer: Integer;  { Area or pointer from ResolveReplyArea }
    Commands: Text;  { File opened using ConfigDir }
  begin
    Assign(Commands, ConfigDir + '\OFFLINE.QWK');
    OpenFile(Commands, -1, 0);
    while not Eof(Commands) do
    begin
      ReadLn(Commands, Line);
      Line := rtrim(Line);
      if (not iskludge(Line)) and (Line <> '') then
      begin
        Command := allcaps(extractword(Line, 1));
        Argument := extractword(Line, 2);
        if Command = 'ADD' then
        begin
          AreaOrPointer := ResolveReplyArea(value(Argument));
          if AreaOrPointer <> -1 then
          begin
            MsgScanFlags.ReadAll := True;
            lprintn(1543);
            savezscanr;
          end;
        end
        else if Command = 'DROP' then
        begin
          AreaOrPointer := ResolveReplyArea(value(Argument));
          if AreaOrPointer <> -1 then
            if CurrentMsgArea.ScanType <> 2 then
            begin
              MsgScanFlags.ReadAll := False;
              lprintn(1544);
              savezscanr;
            end
            else lprintn(1545);
        end
        else if Command = 'RESET' then
        begin
          AreaOrPointer := ResolveReplyArea(value(Argument));
          if AreaOrPointer <> -1 then
          begin
            AreaOrPointer := value(extractword(Line, 3));
            if AreaOrPointer < lomsg then AreaOrPointer := lomsg;
            if AreaOrPointer > himsg then AreaOrPointer := himsg;
            mlastread := AreaOrPointer;
            lprintn(1546);
            savezscanr;
          end;
        end;
      end;
    end;
    Close(Commands);
    kill(ConfigDir + '\OFFLINE.QWK');
  end;

  { Save offline commands using OFFLINE.QWK. }
  procedure SaveOfflineCommands;
  var
    Position: Word;  { Position for SaveOfflineCommands }
    AtEnd: Boolean;  { At end flag for SaveOfflineCommands }
    Commands: Text;  { File opened using ConfigDir }

    { Retrieve line and update EndOfLine. }
    function GetLine(var Position: Word): String;
    var
      C: Char;
      S: String;
      EndOfLine: Boolean;  { End of line flag for GetLine }
    begin
      C := #0;
      EndOfLine := False;
      S := '';
      while not EndOfLine do
      begin
        C := msgbuf^[Position];
        Inc(Position);
        if not (C in [#10, #13, #141]) then S := S + C;
        if (Length(S) = 255) or (Position > msglen) or (C = #13) then
          EndOfLine := True;
      end;
      GetLine := S;
    end;

  begin
    AtEnd := False;
    Position := 1;
    Assign(Commands, ConfigDir + '\OFFLINE.QWK');
    Append(Commands);
    if IOResult = 2 then
    begin
      {$I+} Rewrite(Commands); {$I-}
    end;
    while not AtEnd do
      if Position > msglen then AtEnd := True
      else
      begin
        {$I+} WriteLn(Commands, GetLine(Position)); {$I-}
      end;
    {$I+} Close(Commands); {$I-}
  end;

  { Set sender using addsubfield. }
  procedure SetSender(OriginalSender, PostedSender, UserName: String);
  begin
    addsubfield(2, PostedSender, PJamBuffer(msgptr));
    if allcaps(PostedSender) <> allcaps(UserName) then
      addsubfield(2000, 'REALNAME: ' + UserName, PJamBuffer(msgptr));
    if allcaps(PostedSender) <> allcaps(OriginalSender) then
      lprint(LangStr(1538) + PostedSender);
  end;

  { Save reply and update UserName. }
  procedure SaveReply;
  var
    Reserved: Word;  { Reserved storage }
    Stamp: DateTimeRec;  { Working DateTimeRec record }
    MessageNumber: LongInt;  { Message number for SaveReply }
    UserName: String;  { User name for SaveReply }
    Ok: Boolean;
  begin
    if allcaps(Sender) = 'TELEGARD' then SaveOfflineCommands
    else
    begin
      newmsg(False, Ok);
      if CurrentMsgArea.MBPost = mPubPriv then
        if (Header.Status = '*') or (Header.Status = '+') then
          Include(PJamBuffer(msgptr)^.Header.Attribute, jprivate);
      addsubfield(6, Subject, PJamBuffer(msgptr));
      if mbrealname in CurrentMsgArea.MStatus then UserName := ThisUser.RealName
      else UserName := ThisUser.Name;
      if aacs(CurrentMsgArea.NetACS) then
      begin
        if CurrentMsgArea.Anonymous = atForced then SetSender(Recipient, LangStr(1139), UserName)
        else SetSender(Recipient, Recipient, UserName);
      end
      else
        case CurrentMsgArea.Anonymous of
          atForced: SetSender(Recipient, LangStr(1139), UserName);
          atAnyName: SetSender(Recipient, Recipient, UserName);
          else SetSender(Recipient, UserName, UserName);
        end;
      getorigin;
      addsubfield(3, Sender, PJamBuffer(msgptr));
      saveit(True, True);
      with Header do
      begin
        Stamp.Month := value(Copy(Date, 1, 2));
        Stamp.Day := value(Copy(Date, 4, 2));
        Stamp.Year := value(Copy(Date, 7, 2)) + 1900;
        if Stamp.Year < 1970 then Inc(Stamp.Year, 100);
        Stamp.Hour := value(Copy(Time, 1, 2));
        Stamp.Min := value(Copy(Time, 4, 2));
      end;
      PJamBuffer(msgptr)^.Header.Date := COMMON.dt2unix(Stamp);
      newmix(-1, MessageNumber);
      logpost(False);
    end;
  end;

begin
  SavedPause := pausemode;
  pausemode := 0;
  qwkscan := True;
  SavedScanLoad := ScanAreaLoad;
  ScanAreaLoad := True;
  SavedArea := board;
  lprintn(1533);
  Assign(QWKIndexFile, Config.DataPath + 'QWK.IDX');
  ReplyArchive := Config.QWKPktName + '.REP';
  if (spd <> 'KB') and (not UnpackQWKAtStartup) then
  begin
    ReplyArchive := ConfigDir + '\FILE\' + ReplyArchive;
    TransferProtocol := ThisUser.DefProtocol;
    selectprotocol(False, TransferProtocol);
    if TransferProtocol = '!' then
    begin
      FinishImport(LangStr(1521));
      Exit;
    end;
    LoadProtocol(TransferProtocol);
    if Protocol.Batch then
    begin
      ProtocolList := substitute(Protocol.TempLog, '~PT', ConfigDir);
      kill(ProtocolList);
    end;
    lprintn(1520);
    purgedir(ConfigDir + '\FILE\', '*.*');
    if Protocol.Batch then
    begin
      execbatch(Done, '', TransferProtocol, TransferTime, TransferTime);
      checkdszlog(True, ProtocolList, ReplyArchive, TransferProtocol, Done);
    end
    else execbatch(Done, ReplyArchive, TransferProtocol, TransferTime, TransferTime);
    if not Done then
    begin
      lprintn(1531);
      kill(ReplyArchive);
    end;
  end
  else ReplyArchive := Config.QWKLocalULPath + ReplyArchive;
  if not exist(ReplyArchive) then
  begin
    FinishImport(LangStr(1530));
    Exit;
  end;
  ArchiveType := arctype(ThisUser.QWKArc);
  if ArchiveType = 0 then
  begin
    FinishImport(LangStr(1522));
    Exit;
  end;
  arcdecomp(Done, ArchiveType, ReplyArchive, ConfigDir + '\MAIL', '*.*', True);
  if not Done then
  begin
    FinishImport(LangStr(1529));
    Exit;
  end;
  MessageFile := ConfigDir + '\MAIL\' + Config.QWKPktName + '.MSG';
  if not exist(MessageFile) then
  begin
    FinishImport(LangStr(1541));
    Exit;
  end;
  Assign(Replies, MessageFile);
  OpenFile(Replies, 64, 1);
  if IOResult <> 0 then
  begin
    FinishImport(LangStr(1532));
    Exit;
  end;
  {$I+} BlockRead(Replies, PacketID[1], 128, HeaderRead); {$I-}
  if (IOResult <> 0) or (HeaderRead <> 128) then
  begin
    {$I+} Close(Replies); {$I-}
    FinishImport(LangStr(1532));
    Exit;
  end;
  PacketID[0] := #128;
  if rtrim(Copy(PacketID, 1, 8)) <> Config.QWKPktName then
  begin
    {$I+} Close(Replies); {$I-}
    FinishImport(LangStr(1528));
    Exit;
  end;
  lprintn(1534);
  lprintn(1535);
  Done := False;
  ReplyNumber := 1;
  board := -1;
  clearparams;
  while not Done do
  begin
    {$I+} BlockRead(Replies, Header, SizeOf(Header), BodyRead); {$I-}
    if (IOResult <> 0) or (BodyRead <> 128) then
    begin
      {$I+} Close(Replies); {$I-}
      FinishImport(LangStr(1532));
      Exit;
    end;
    Recipient := caps(ReadField(Header.MsgFrom, 25));
    Sender := caps(ReadField(Header.MsgTo, 25));
    Subject := ReadField(Header.Subject, 25);
    Blocks := value(ReadField(Header.Blocks, 6)) - 1;
    Area := ResolveReplyArea(value(ReadField(Header.Number, 7)));
    setparam(1, Recipient);
    setparam(2, Sender);
    setparam(3, Subject);
    if Area = -1 then
    begin
      {$I+} Seek(Replies, FilePos(Replies) + Blocks * LongInt(128)); {$I-}
      lprintn(1537);
    end
    else
    begin
      lprintn(1536);
      if Blocks > 248 then msglen := 31744
      else msglen := Blocks * 128;
      {$I+} BlockRead(Replies, msgbuf^, msglen, BodyRead); {$I-}
      if (IOResult <> 0) or (BodyRead <> msglen) then
      begin
        lprintn(1527);
        Done := True;
      end
      else
      begin
        Blocks := Blocks - msglen div 128;
        if Blocks > 0 then
        begin
          {$I+} Seek(Replies, FilePos(Replies) + Blocks * LongInt(128)); {$I-}
        end;
        NormalizeText;
        SaveReply;
      end;
    end;
    Inc(ReplyNumber);
    {$I+}
    if FilePos(Replies) >= FileSize(Replies) then Done := True;
    {$I-}
  end;
  if exist(ConfigDir + '\OFFLINE.QWK') then
  begin
    lprintn(1542);
    ApplyOfflineCommands;
  end;
  {$I+} Close(Replies); {$I-}
  if (spd <> 'KB') or UnpackQWKAtStartup then Done := True
  else
  begin
    nl;
    Done := pynq(LangStr(1547), False);
  end;
  if Done then kill(ReplyArchive);
  initbrd(SavedArea);
  MsgGetRange;
  pausemode := SavedPause;
  ScanAreaLoad := SavedScanLoad;
  qwkscan := False;
end;


{ Update QWKFromYou and QWKBWCtrl during qwkconfig. }
procedure qwkconfig(var User: UserRec; S: astr);
var
  Reserved: Word;  { Reserved storage }

  { Choose archive and update Extensions. }
  procedure ChooseArchive;
  var
    Reserved: Word;  { Reserved storage }
    Extensions: String;  { Extensions for ChooseArchive }
  begin
    Extensions := listarctypes;
    if Extensions = '' then lprintn(1590)
    else
    begin
      lprint(LangStr(1591) + Extensions);
      lprintn(1592);
      Extensions := '';
      inputset(LangStr(1593), Extensions, 3, ['!', '#'..'&', '(', ')', '-', '0'..'9',
        '@'..'Z', '^', '_', '{', '}', '~']);
      if Extensions <> '' then
        if Extensions <> User.QWKArc then
          if arctype(Extensions) <> 0 then User.QWKArc := Extensions
          else lprintn(1594);
    end;
  end;

  { Apply preference and update Enabled. }
  procedure ApplyPreference(var Enabled: Boolean; Policy: Byte);
  begin
    case Policy of
      0: Enabled := not Enabled;
      1: Enabled := True;
      2: Enabled := False;
    end;
  end;

begin
  with User do
    case Integer(value(S)) of
      1: ChooseArchive;
      2: QWKFromYou := not QWKFromYou;
      3: QWKBWCtrl := not QWKBWCtrl;
      4: ApplyPreference(QWKNews, Config.QWKNews);
      5: ApplyPreference(QWKWelcome, Config.QWKWelcome);
      6: ApplyPreference(QWKGoodbye, Config.QWKGoodbye);
      7: ApplyPreference(QWKNewFiles, Config.QWKNewFiles);
      8: ApplyPreference(QWKSession, Config.QWKSession);
      9: QWKPointer := not QWKPointer;
    end;
end;

end.
