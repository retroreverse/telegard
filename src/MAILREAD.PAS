{ Message area selection and date scans. }
unit MAILREAD;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure mbasechange(Selection: String);
procedure chbds(ReadAll: Boolean);
procedure datescan;
procedure nscan(Selection: String; Mode: Byte);
procedure post(Area: Integer);
procedure scanmessages(Area: Integer);
procedure stitles(Area: Integer);
procedure newmbases;
procedure postfile(Area: Integer; FileName, Subject, FromName, ToName, Address: astr);

implementation

uses
  CUser, MAILWRIT, Common3, MsgBase, Mail3, Squish, MsgCtrl;

{ Update Since and AllAreas during datescan. }
procedure datescan;
var
  Since: String[8];  { Since for datescan }
  AllAreas: Boolean;  { All areas from pynq }
begin
  nl;
  Since := date;
  inputdate(LangStr(1480), Since);
  if Since = '' then
    lprintn(1481)
  else
  begin
    AllAreas := pynq(LangStr(1482), False);
    if pynq(LangStr(1479), False) then
    begin
      msgpointdate(str2unix(Since), False, AllAreas);
      lprintn(1484);
    end;
  end;
end;

{ Update Area and Choice during mbasechange. }
procedure mbasechange(Selection: String);
var
  Choice: String[3];  { Selected option }
  Area: Integer;  { Area from value }
  Done: Boolean;  { Signals completion of the loop }
begin
  if Selection <> '' then
  begin
    if isdigit(Selection[1]) then
    begin
      Area := value(Selection);
      if Area < numboards then
      begin
        changeboard(Area);
        if Pos(';', Selection) > 0 then
        begin
          Choice := Copy(Selection, Pos(';', Selection) + 1, 255);
          MenuOverridePath := Config.MenuPath + Choice + '.MNU';
          MenuOverride := True;
        end;
        MsgAreaChanged := True;
      end;
    end;
    case Selection[1] of
      '+':
        begin
          Area := board;
          if Area >= numboards then Area := 0
          else repeat
            Inc(Area);
            changeboard(Area);
          until (Area = board) or (Area > numboards);
          if Area <> board then
          begin
            lprintn(1006);
            changeboard(board);
          end
          else MsgAreaChanged := True;
        end;
      '-':
        begin
          Area := board;
          if board <= 0 then Area := numboards
          else repeat
            Dec(Area);
            changeboard(Area);
          until (Area = board) or (Area <= 0);
          if Area <> board then
          begin
            lprintn(1007);
            changeboard(board);
          end
          else MsgAreaChanged := True;
        end;
      'L': mbaselist(False, False);
    end;
  end
  else
  begin
    if Novice in ThisUser.Flags then mbaselist(False, False);
    nl;
    Done := False;
    while not Done and not HangUp do
    begin
      Choice := '';
      inputmain(LangStr(1004), Choice, ['0'..'9', '?', LangChar(1005, 1)], 0, 5, 1, 0);
      if (Choice = '') or (Choice = LangChar($3ED, 1)) then Done := True
      else if Choice = '?' then
      begin
        mbaselist(False, False);
        nl;
      end
      else if Choice <> '' then
      begin
        Area := cmbase(False, value(Choice));
        if (Area >= 0) and (Area < numboards) then
        begin
          changeboard(Area);
          Done := True;
        end;
      end;
    end;
    MsgAreaChanged := True;
  end;
end;

{ Update SavedArea and SavedLoadFlag during chbds. }
procedure chbds(ReadAll: Boolean);
var
  Selection: String[70];  { Selection from trim }
  RangeText: String[11];  { Range text for chbds }
  SavedLoadFlag: Boolean;  { Saved load flag flag for chbds }
  Action: Byte;  { Action for chbds }
  Area, First, Last, Index, SavedArea: Integer;  { Area, first, last, index and saved area for chbds }
  Done: Boolean;  { Signals completion of the loop }
begin
  SavedArea := board;
  SavedLoadFlag := ScanAreaLoad;
  if ReadAll then ScanAreaLoad := True;
  if Novice in ThisUser.Flags then
  begin
    mbaselist(ReadAll, True);
    nl;
  end
  else nl;
  Done := False;
  while not Done and not HangUp do
  begin
    Selection := '';
    inputmain(aonoff(ReadAll, LangStr(1011), LangStr(1014)), Selection,
      [' ', '+', '-', '0'..'9', '?', LangChar(1018, 1)], 0, 70, 1, 0);
    Selection := trim(Selection);
    if (Selection = '') or (Selection = LangChar($3FA, 1)) then Done := True
    else if Selection = '?' then
    begin
      mbaselist(ReadAll, True);
      nl;
    end
    else if Selection <> '' then
    begin
      nl;
      Selection := ltrim(Selection);
      while Length(Selection) > 0 do
      begin
        if Pos(' ', Selection) > 0 then
        begin
          RangeText := Copy(Selection, 1, Pos(' ', Selection) - 1);
          Delete(Selection, 1, Pos(' ', Selection));
          Selection := ltrim(Selection);
        end
        else
        begin
          RangeText := Selection;
          Selection := '';
        end;
        Action := 0;
        if (RangeText[1] = '+') or (RangeText[1] = '-') then
        begin
          if RangeText[1] = '+' then Action := 1;
          if RangeText[1] = '-' then Action := 2;
          Delete(RangeText, 1, 1);
        end;
        if Pos('-', RangeText) > 0 then
        begin
          First := value(Copy(RangeText, 1, Pos('-', RangeText) - 1));
          Last := value(Copy(RangeText, Pos('-', RangeText) + 1, Length(RangeText)));
        end
        else
        begin
          First := value(RangeText);
          Last := value(RangeText);
        end;
        if First <= Last then
          if (First >= 0) and (Last < numboards) then
            for Index := First to Last do
            begin
              Area := cmbase(False, Index);
              initbrd(Area);
              if mbaseac(Area) then
                if (Area >= 0) and (Area < numboards) then
                begin
                  if CurrentMsgArea.ScanType = 2 then
                  begin
                    lprintn(1017);
                    MsgScanFlags.ReadAll := True;
                    MsgScanFlags.ReadNew := True;
                  end
                  else
                  begin
                    if ReadAll then
                      case Action of
                        0: MsgScanFlags.ReadAll := not MsgScanFlags.ReadAll;
                        1: MsgScanFlags.ReadAll := True;
                        2: MsgScanFlags.ReadAll := False;
                      end
                    else
                      case Action of
                        0: MsgScanFlags.ReadNew := not MsgScanFlags.ReadNew;
                        1: MsgScanFlags.ReadNew := True;
                        2: MsgScanFlags.ReadNew := False;
                      end;
                    if ReadAll then
                    begin
                      if MsgScanFlags.ReadAll then lprintn(1013)
                      else lprintn(1012);
                    end
                    else if MsgScanFlags.ReadNew then lprintn(1016)
                      else lprintn(1015);
                  end;
                  savezscanr;
                end;
            end;
      end;
      nl;
    end;
  end;
  ScanAreaLoad := SavedLoadFlag;
  MsgAreaChanged := True;
  loadboard(SavedArea);
end;

{ Scan messages using initbrd. }
procedure scanmessages(Area: Integer);
var
  MsgNum: Integer;  { Message number from value }
  Text: String[40];  { Text from LangStr }
  Key: Char;  { Key from LangChar }
  Mode: Byte;  { Mode for scanmessages }
  ReadMessages, Done: Boolean;  { Read messages and done flag for scanmessages }
begin
  lil := 0;
  Done := False;
  ReadMessages := False;
  initbrd(Area);
  if not aacs(CurrentMsgArea.ReadACS) then lprintn($578)
  else if himsg > 0 then
  begin
    if CurrentMsgArea.InfoFile <> '' then printf(CurrentMsgArea.InfoFile);
    lprintn(1401);
    lprintn(1402);
    lprintn(1403);
    lpromptn(1404);
    onek(Key, LangStr(1405) + #13);
    if Key = #13 then Key := LangChar(1405, 1);
    if LangChar(1405, 8) <> Key then
    begin
      if (LangChar($57D, 3) = Key) or (LangChar($57D, 7) = Key) then
      begin
        MsgNum := mlastread + 1;
        if MsgNum <= himsg then
        begin
          Mode := 7;
          if LangChar(1405, 7) = Key then Mode := 4;
          readmsg(Done, MsgNum, Mode);
          ReadMessages := True;
        end;
      end
      else
      begin
        if LangChar(1405, 4) = Key then
        begin
          searchkey := '';
          input(LangStr(1406), searchkey, 71, 1, 0);
          if searchkey = '' then Exit;
          bmsetup(searchkey);
        end;
        lprintn(1407);
        Text := LangStr(1408);
        if LangChar(1405, 5) = Key then Text := LangStr(1409);
        clearparams;
        setparam(1, Text);
        lpromptn(1410);
        scaninput(Text, LangChar(1411, 1), True, True, 5);
        MsgNum := value(Text);
        if Text = '' then
        begin
          MsgNum := lomsg;
          if LangChar(1405, 5) = Key then MsgNum := himsg;
        end;
        if (MsgNum >= lomsg) and (MsgNum <= himsg) then
        begin
          Mode := 0;
          if LangChar(1405, 4) = Key then
          begin
            if pynq(LangStr(1413), False) then Mode := 5
            else Mode := 6;
          end
          else if LangChar(1405, 5) = Key then Mode := 1
          else if LangChar(1405, 2) = Key then Mode := 2
          else if LangChar(1405, 6) = Key then Mode := 3;
          readmsg(Done, MsgNum, Mode);
          ReadMessages := True;
        end;
      end;
    end;
    if ReadMessages then
    begin
      Text := 'Read messages (';
      case Mode of
        0: Text := Text + 'forward';
        1: Text := Text + 'reverse';
        2: Text := Text + 'to user';
        3: Text := Text + 'by user';
        7: Text := Text + 'new';
        4: Text := Text + 'personal';
        5: Text := Text + 'text search';
        6: Text := Text + 'subject search';
      end;
      Text := Text + ') in area `0E';
      syslog(Text + CurrentMsgArea.Name + '`07 (' + curconf + ')');
    end;
  end
  else lprintn(1412);
end;

{ Update lil and MsgNum during stitles. }
procedure stitles(Area: Integer);
var
  MsgNum: LongInt;  { Message number from value }
  Key: Char;  { Key for stitles }
  Start: String[5];  { Start for stitles }
begin
  lil := 0;
  initbrd(Area);
  if not aacs(CurrentMsgArea.ReadACS) then lprintn($578)
  else if himsg > 0 then
  begin
    lprintn(1415);
    lprintn(1407);
    clearparams;
    setparam(1, LangStr(1408));
    lpromptn(1410);
    scaninput(Start, LangChar(1411, 1), True, True, 5);
    MsgNum := value(Start);
    if Start = '' then MsgNum := lomsg;
    if (MsgNum >= lomsg) and (MsgNum <= himsg) then
    begin
      syslog('Scanned titles in message area `0E' + CurrentMsgArea.Name + '`07 (' + curconf + ')');
      while ((MsgNum >= lomsg) and (MsgNum <= himsg)) and not HangUp do
      begin
        browsetitles(MsgNum, False, False);
        if MsgNum <> himsg then
        begin
          lpromptn(1416);
          onek(Key, LangChar(1417, 1) + #13);
          if LangChar(1417, 1) = Key then MsgNum := himsg;
        end;
        Inc(MsgNum);
      end;
    end;
  end
  else lprintn(1412);
end;

{ Update lil and abort during nscan. }
procedure nscan(Selection: String; Mode: Byte);
var
  Done: Boolean;  { Signals completion of the loop }
  Area, SavedArea: Integer;  { Area and saved area for nscan }

  { Read area using changeboard. }
  procedure ReadArea(Area: Integer; ShowTitle: Boolean; var Done: Boolean);
  var
    MsgNum: Integer;  { Message number for ReadArea }
  begin
    if not Done then
    begin
      changeboard(Area);
      if board = Area then
      begin
        lil := 0;
        MsgNum := lomsg;
        initbrd(Area);
        if ShowTitle then statline(LangStr(1250));
        if himsg >= 0 then
        begin
          MsgNum := mlastread + 1;
          if MsgNum <= himsg then readmsg(Done, MsgNum, Mode)
          else Done := False;
        end;
        if not Done then lil := 0;
      end;
      wkey;
      if abort then Done := True;
    end;
  end;

  { Scan all and update JamReal. }
  procedure ScanAll(ListOnly: Boolean);
  var
    Area: Integer;  { Area for ScanAll }
    Found, MsgNum: LongInt;  { Found and message number for ScanAll }
    ReadThisArea, Done: Boolean;  { Read this area and done flag for ScanAll }
    JamReal, JamAlias, SquishReal, SquishAlias: LongInt;  { JAM real, JAM alias, squish real and squish alias for ScanAll }
  begin
    JamReal := crc32str(lowcase(ThisUser.RealName));
    JamAlias := crc32str(lowcase(ThisUser.Name));
    SquishReal := SquishHash(ThisUser.RealName[1], Length(ThisUser.RealName));
    SquishAlias := SquishHash(ThisUser.Name[1], Length(ThisUser.Name));
    if ListOnly then lprintn(1420)
    else syslog('Scanned all areas for ' + aonoff(Mode = 7, 'new', 'personal') +
      ' messages (' + curconf + ')');
    Area := 0;
    Found := 0;
    Done := False;
    repeat
      changeboard(Area);
      if board = Area then
      begin
        initbrd(Area);
        if Mode = 4 then
        begin
          if not ListOnly then statline(LangStr($4E2));
          MsgNum := countmsgs(mlastread + 1, JamReal, JamAlias, SquishReal, SquishAlias, ListOnly);
          if ListOnly and (MsgNum > 0) then
          begin
            setparam(1, cstrl(MsgNum));
            lprintn(1421);
            Inc(Found);
            ReadThisArea := False;
          end
          else ReadThisArea := MsgNum > 0;
        end
        else ReadThisArea := True;
        if ReadThisArea then
          if MsgScanFlags.ReadNew or (CurrentMsgArea.ScanType = 2) then
            ReadArea(Area, Mode = 7, Done);
      end;
      wkey;
      Inc(Area);
    until HangUp or (Done or (abort or (Area >= numboards)));
    if ListOnly and (Found = 0) then
    begin
      lprintn(1422);
      Selection := '';
    end;
  end;

begin
  nl;
  lil := 0;
  abort := False;
  Done := False;
  SavedArea := board;
  Selection := allcaps(Selection);
  Area := value(Selection);
  statline('');
  if Selection <> '' then
  begin
    if (Mode = 4) and ((Selection = 'P') or (Selection = 'L')) then
    begin
      ScanAll(True);
      if Selection = 'P' then
        if pynq(LangStr(1423), False) then ScanAll(False);
    end
    else if Selection = 'G' then ScanAll(False)
    else if Selection = 'C' then ReadArea(board, True, Done)
    else if (Area >= 0) and (Area < numboards) then ReadArea(Area, True, Done)
    else lprint(LangStr(393) + ' M' + aonoff(Mode = 7, 'N', 'W') + LangStr(394));
  end
  else if pynq(aonoff(Mode = 7, LangStr(1418), LangStr(1419)), False) then
  begin
    nl;
    ScanAll(False);
  end
  else
  begin
    nl;
    ReadArea(board, True, Done);
  end;
  nl;
  loadboard(SavedArea);
end;

{ Update SavedArea and tostat during post. }
procedure post(Area: Integer);
var
  SavedArea: Integer;  { Saved area for post }
  Ok: Boolean;
  UserNum: LongInt;  { User record number }
begin
  SavedArea := board;
  initbrd(Area);
  if not okpost(True) then
  begin
    newmsg(False, Ok);
    tostat := 10;
    substat := 10;
    edstat := 10;
    inputto('', '', Ok);
    ptl('', False, Ok);
    setfrom('');
    checkprivate(Ok);
    inmsg(False, False, False, 0, UserNum, Ok);
    if Ok then logpost(True);
  end;
  initbrd(SavedArea);
  if board = Area then MsgGetRange;
end;

{ Update SavedArea and msglen during postfile. }
procedure postfile(Area: Integer; FileName, Subject, FromName, ToName, Address: astr);
var
  SavedArea: Integer;  { Saved area for postfile }
  Ok: Boolean;
  MsgNum: LongInt;  { Message number for postfile }
  FirstLine: Integer;  { First line for postfile }
begin
  SavedArea := board;
  if exist(Config.TextPath + FileName) then
  begin
    initbrd(Area);
    newmsg(False, Ok);
    msglen := 0;
    tostat := 11;
    substat := 11;
    edstat := 9;
    FromName := mci(FromName);
    if FromName = '' then FromName := 'SysOp';
    ToName := mci(ToName);
    if ToName = '' then
      if mbrealname in CurrentMsgArea.MStatus then ToName := ThisUser.RealName
      else ToName := ThisUser.Name;
    Address := mci(Address);
    Subject := mci(Subject);
    if Subject = '' then Subject := FileName;
    inputto(ToName, Address, Ok);
    ptl(Subject, False, Ok);
    setfrom(FromName);
    FileName := Config.TextPath + FileName;
    FirstLine := 1;
    readmsgfile(FileName, True, False, Ok, FirstLine);
    saveit(True, False);
    if Ok then
    begin
      newmix(-1, MsgNum);
      MsgMaxMsgs(MsgNum, MsgNum);
      sl1('File ' + FileName + ' posted to area `0E' + CurrentMsgArea.Name + '`07');
    end
    else sl1('Unable to post file ' + FileName + '; parameter error.');
    initbrd(SavedArea);
    if board = Area then MsgGetRange;
  end
  else sl1('Unable to post file ' + Config.TextPath + FileName + '; file missing.');
end;

{ Update SavedArea and SavedLoadFlag during newmbases. }
procedure newmbases;
var
  Area, SavedArea: Integer;  { Area and saved area for newmbases }
  SavedLoadFlag: Boolean;  { Saved load flag flag for newmbases }
  Found: Integer;  { Indicates a matching entry }
begin
  SavedArea := Integer(board);
  SavedLoadFlag := ScanAreaLoad;
  ScanAreaLoad := True;
  Found := 0;
  for Area := 1 to Integer(numboards) do
  begin
    loadboard(Area);
    if (LongInt(Area) = board) and (CurrentMsgArea.CreateDate >= ThisUser.LastDate) then
      if aacs(CurrentMsgArea.ReadACS) then
      begin
        if Found = 0 then lprintn(1425);
        lprintn(1426);
        Inc(Found);
      end;
  end;
  if Found = 0 then lprintn(1427);
  ScanAreaLoad := SavedLoadFlag;
  loadboard(SavedArea);
end;

end.
