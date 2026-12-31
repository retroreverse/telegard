unit SYSOP8;

{ Message Area Manager. }
{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

uses Common;

const
  MessageAreasChanged: Boolean = False;

procedure boardedit;
function MessageFlags(Area: MAreaRec): String;
function MessageAreaType(Number: Integer; Area: MAreaRec): astr;
function msgformat(Format: Byte): String;
procedure getaddr(var Address: Byte);
function PostingType(Area: MAreaRec): String;
procedure InsertMessageAreas(Index, Count: Integer);
procedure CopyMessageArea(Source, Destination: Integer);
procedure DeleteMessageArea(Index: Integer);
procedure MoveMessageArea(Source, Destination: Integer);
procedure FixedOptionNotice;
function AreaNetworkAddress: String;
procedure EditMessageArea(Index: Word);
function scantype(Scan: Byte): String;

implementation

uses
  DEFIMPRT, Common3, MsgCtrl, Logon2, MsgBase, SysOp21, DosFile;

{ Retrieve address using mln. }
procedure getaddr(var Address: Byte);
var
  Row, Column: Byte;  { Row and column for getaddr }
  Text: String[25];  { Text for getaddr }
begin
  nl;
  for Row := 1 to 5 do
  begin
    for Column := 1 to 4 do
      with NetworkSettings.NetAddr[Row + (Column - 1) * 5] do
      begin
        if Addr.Zone = 0 then
          Text := '`0B' + LangStr(7)
        else
          Text := '`0E' + addrstr(Addr.Zone, Addr.Net, Addr.Node, Addr.Point);
        sprompt(mln('`07' +
          mln(cstrl(Row + (Column - 1) * 5) + '.', 4) + Text, 19));
      end;
    nl;
  end;
  nl;
  ini('`09Enter network address (1-20): `1F', Address, 1, 20);
end;

{ Return Flags. }
function MessageFlags(Area: MAreaRec): String;
var
  Flags: String[12];  { Flags for MessageFlags }
begin
  Flags := '';
  Flags := Flags + aonoff(mbrealname in Area.MStatus, 'R', '-');
  Flags := Flags + aonoff(mbvisible in Area.MStatus, 'V', '-');
  Flags := Flags + aonoff(mbnopubstat in Area.MStatus, 'P', '-');
  Flags := Flags + aonoff(mbnocredit in Area.MStatus, 'N', '-');
  Flags := Flags + aonoff(mbfattach in Area.MStatus, 'F', '-');
  Flags := Flags + '/';
  Flags := Flags + aonoff(mb8bit in Area.MStatus, '8', '-');
  Flags := Flags + aonoff(mbansi in Area.MStatus, 'A', '-');
  Flags := Flags + aonoff(mbstripcolour in Area.MStatus, 'C', '-');
  Flags := Flags + aonoff(mbstrip in Area.MStatus, 'S', '-');
  Flags := Flags + aonoff(mbaddtear in Area.MStatus, 'T', '-');
  MessageFlags := Flags;
end;

{ Evaluate MessageAreaType using Number and Area. }
function MessageAreaType(Number: Integer; Area: MAreaRec): astr;
begin
  if Number = 0 then
    MessageAreaType := 'Email'
  else
    case Area.MBType of
      1: MessageAreaType := 'Local';
      2: if mbinternet in Area.MStatus then
           MessageAreaType := 'Internet Email'
         else
           MessageAreaType := 'Netmail';
      3: if mbinternet in Area.MStatus then
           MessageAreaType := 'Newsgroup'
         else
           MessageAreaType := 'Echomail';
    end;
end;

{ Evaluate msgformat using Format. }
function msgformat(Format: Byte): String;
begin
  case Format of
    2: msgformat := 'Squish';
    1: msgformat := 'JAM';
  end;
end;

{ Scan type. }
function scantype(Scan: Byte): String;
begin
  case Scan of
    0: scantype := 'Default ON';
    1: scantype := 'Default OFF';
    2: scantype := 'Mandatory';
  end;
end;

{ Evaluate PostingType using Area and MBPost. }
function PostingType(Area: MAreaRec): String;
begin
  case Area.MBPost of
    1: PostingType := 'Public';
    2: PostingType := 'Private';
    3: PostingType := 'Public/Private';
  end;
end;

{ Insert message areas and update CurrentMsgArea.Name. }
procedure InsertMessageAreas(Index, Count: Integer);
var
  I: Integer;
begin
  if Count <> 0 then
  begin
    if Count <> 1 then
      syslog('* Inserted ' + cstrl(Count) + ' new message areas')
    else
      syslog('* Inserted 1 new message area');
    OpenFile(MsgAreaFile, 18, SizeOf(MAreaRec));
    for I := numboards - 1 downto Index do
    begin
      Seek(MsgAreaFile, I);
      Read(MsgAreaFile, CurrentMsgArea);
      Seek(MsgAreaFile, (I + 1) + (Count - 1));
      Write(MsgAreaFile, CurrentMsgArea);
    end;
    sprint('`07Updating message area index (MAREAS.IDX) . . . ');
    ShiftAreaIdx(Index, Count, True);
    FillChar(CurrentMsgArea, SizeOf(MAreaRec), 0);
    CurrentMsgArea.Name := '<< New Message Area >>';
    CurrentMsgArea.MsgPath := Config.MsgPath;
    CurrentMsgArea.ReadACS := NetworkSettings.ReadACS;
    CurrentMsgArea.PostACS := NetworkSettings.PostACS;
    CurrentMsgArea.SysOpACS := NetworkSettings.SysOpACS;
    CurrentMsgArea.NetACS := '%';
    CurrentMsgArea.MaxMsgs := 50;
    CurrentMsgArea.MaxDays := $FFFF;
    CurrentMsgArea.MBType := 1;
    CurrentMsgArea.MBPost := 1;
    CurrentMsgArea.MBFormat := NetworkSettings.AreaFormat;
    CurrentMsgArea.ScanType := NetworkSettings.AreaScan;
    CurrentMsgArea.Anonymous := 1;
    CurrentMsgArea.Addr := NetworkSettings.DefAddr;
    CurrentMsgArea.Origin := NetworkSettings.Origin;
    CurrentMsgArea.Kludge_Color := NetworkSettings.Kludge_Color;
    CurrentMsgArea.Quote_Color := NetworkSettings.Quote_Color;
    CurrentMsgArea.Tear_Color := NetworkSettings.Tear_Color;
    CurrentMsgArea.Origin_Color := NetworkSettings.Origin_Color;
    CurrentMsgArea.Text_Color := NetworkSettings.Text_Color;
    CurrentMsgArea.CreateDate := ltime;
    for I := 1 to Count do
    begin
      Seek(MsgAreaFile, I - 1 + Index);
      Write(MsgAreaFile, CurrentMsgArea);
    end;
    Close(MsgAreaFile);
    Inc(numboards, Count);
    MessageAreasChanged := True;
  end;
end;

{ Copy message area and update CurrentMsgArea.FileName. }
procedure CopyMessageArea(Source, Destination: Integer);
var
  I: Integer;
begin
  syslog('* Inserted new message area (copied)');
  OpenFile(MsgAreaFile, 18, SizeOf(MAreaRec));
  for I := numboards - 1 downto Destination do
  begin
    Seek(MsgAreaFile, I);
    Read(MsgAreaFile, CurrentMsgArea);
    Seek(MsgAreaFile, I + 1);
    Write(MsgAreaFile, CurrentMsgArea);
  end;
  sprint('`07Updating message area index (MAREAS.IDX) . . . ');
  ShiftAreaIdx(Destination, 1, True);
  if Destination < Source then Inc(Source);
  Seek(MsgAreaFile, Source);
  Read(MsgAreaFile, CurrentMsgArea);
  Seek(MsgAreaFile, Destination);
  CurrentMsgArea.FileName := '';
  CurrentMsgArea.QWKIndex := 0;
  CurrentMsgArea.CreateDate := ltime;
  Write(MsgAreaFile, CurrentMsgArea);
  Close(MsgAreaFile);
  Inc(numboards);
  MessageAreasChanged := True;
end;

{ Delete message area and update MessageAreasChanged. }
procedure DeleteMessageArea(Index: Integer);
var
  I: Integer;
  Area: MAreaRec;  { Data read from MsgAreaFile }
begin
  OpenFile(MsgAreaFile, 64, SizeOf(MAreaRec));
  Seek(MsgAreaFile, Index);
  Read(MsgAreaFile, CurrentMsgArea);
  Close(MsgAreaFile);
  nl;
  sprint('`07Selected area: `0E' + CurrentMsgArea.Name);
  if pynq('`0CDelete this? [~&Y]: `0B', False) then
  begin
    syslog('* Deleted message area: `0E' + CurrentMsgArea.Name + '`07');
    OpenFile(MsgAreaFile, 18, SizeOf(MAreaRec));
    for I := Index to numboards - 2 do
    begin
      Seek(MsgAreaFile, I + 1);
      Read(MsgAreaFile, Area);
      Seek(MsgAreaFile, I);
      Write(MsgAreaFile, Area);
    end;
    Seek(MsgAreaFile, numboards - 1);
    Truncate(MsgAreaFile);
    Close(MsgAreaFile);
    sprint('`07Updating message area index (MAREAS.IDX) . . . ');
    ShiftAreaIdx(Index, -1, True);
    Dec(numboards);
    MessageAreasChanged := True;
    DeleteAreaIdx(CurrentMsgArea.FileName, True);
    if pynq('`0CDelete message files? [~&Y]: `0B', True) then
      MsgErase;
  end;
end;

{ Move message area and update Step. }
procedure MoveMessageArea(Source, Destination: Integer);
var
  I, Step, Count: Integer;  { I, step and count for MoveMessageArea }
  SavedArea: MAreaRec;  { Data read from MsgAreaFile }
begin
  OpenFile(MsgAreaFile, 18, SizeOf(MAreaRec));
  Seek(MsgAreaFile, Source);
  Read(MsgAreaFile, SavedArea);
  Count := FileSize(MsgAreaFile);
  if Destination > Source then Dec(Destination);
  I := Source;
  if Source > Destination then Step := -1 else Step := 1;
  while I <> Destination do
  begin
    if I + Step < Count then
    begin
      Seek(MsgAreaFile, I + Step);
      Read(MsgAreaFile, CurrentMsgArea);
      Seek(MsgAreaFile, I);
      Write(MsgAreaFile, CurrentMsgArea);
    end;
    Inc(I, Step);
  end;
  Seek(MsgAreaFile, Destination);
  Write(MsgAreaFile, SavedArea);
  Close(MsgAreaFile);
  sprint('`07Updating message area index (MAREAS.IDX) . . . ');
  MoveAreaIdx(Destination, Source, True);
  MessageAreasChanged := True;
end;

{ Call pausemsg from FixedOptionNotice. }
procedure FixedOptionNotice;
begin
  pausemsg('Sorry, this option cannot be changed for this area.');
end;

{ Evaluate AreaNetworkAddress using CurrentMsgArea and Addr. }
function AreaNetworkAddress: String;
begin
  if (CurrentMsgArea.Addr = 0) and (CurrentMsgArea.MBType = 2) then
    AreaNetworkAddress := 'AKA matching'
  else
    with NetworkSettings.NetAddr[CurrentMsgArea.Addr].Addr do
      AreaNetworkAddress := addrstr(Zone, Net, Node, Point);
end;

{ Edit message area using OpenFile. }
procedure EditMessageArea(Index: Word);
var
  ReservedBeforeText: array[1..128] of Byte; { Original frame space. }
  Text: String;  { Text for EditMessageArea }
  ReservedBeforePath: array[1..768] of Byte; { Original frame space. }
  DefaultPath: String;  { Default path for EditMessageArea }
  ReservedBeforeKeys: array[1..4] of Byte; { Original frame space. }
  ReservedKey: Byte;  { Reserved storage }
  Key, Choice: Char;  { Key and choice for EditMessageArea }
begin
  Key := ' ';
  OpenFile(MsgAreaFile, 64, SizeOf(MAreaRec));
  Seek(MsgAreaFile, Index);
  Read(MsgAreaFile, CurrentMsgArea);
  Close(MsgAreaFile);
  repeat
    if Key <> '?' then
    begin
      sysophead('Message Area Manager - Editing #' + cstrl(Index) +
        ' of ' + cstrl(numboards - 1));
      printopt('A. Description    ', '`0E' + CurrentMsgArea.Name);
      printopt('B. Filename       ', CurrentMsgArea.FileName);
      printopt('C. Storage path   ', qstr(CurrentMsgArea.MsgPath));
      printopt2(55, 'D. Area format    ', msgformat(CurrentMsgArea.MBFormat),
        'Date   ', '`0E' + unix2ufmt(CurrentMsgArea.CreateDate) + ' ' +
        FormatTimeStamp('%h:%n', CurrentMsgArea.CreateDate));
      printopt2(55, 'E. Area type      ', MessageAreaType(Index, CurrentMsgArea),
        'QWK-Index   ', '`0E' + cstrl(CurrentMsgArea.QWKIndex));
      printopt('F. Reading ACS    ', qstr(CurrentMsgArea.ReadACS));
      printopt('G. Posting ACS    ', qstr(CurrentMsgArea.PostACS));
      printopt('H. SysOp ACS      ', qstr(CurrentMsgArea.SysOpACS));
      printopt('I. Network ACS    ', qstr(CurrentMsgArea.NetACS));
      printopt('K. Colours        ',
        colorcode(CurrentMsgArea.Text_Color) + 'Text(' +
        cstrl(CurrentMsgArea.Text_Color) + ') ' +
        colorcode(CurrentMsgArea.Kludge_Color) + 'Kludge(' +
        cstrl(CurrentMsgArea.Kludge_Color) + ') ' +
        colorcode(CurrentMsgArea.Quote_Color) + 'Quote(' +
        cstrl(CurrentMsgArea.Quote_Color) + ') ' +
        colorcode(CurrentMsgArea.Tear_Color) + 'Tear(' +
        cstrl(CurrentMsgArea.Tear_Color) + ') ' +
        colorcode(CurrentMsgArea.Origin_Color) + 'Origin(' +
        cstrl(CurrentMsgArea.Origin_Color) + ')');
      printopt('L. Origin line    ', aonoff(CurrentMsgArea.MBType <> 1,
        qstr(CurrentMsgArea.Origin), '`0EN/A'));
      nl;
      printopt2(39, 'M. Mail address   ', aonoff(CurrentMsgArea.MBType <> 1,
        AreaNetworkAddress, '`0EN/A'), 'R. Scan type       ', scantype(CurrentMsgArea.ScanType));
      printopt2(39, 'N. Mail flags     ', MessageFlags(CurrentMsgArea),
        'S. Info filename   ', aonoff(CurrentMsgArea.InfoFile = '', '`0EN/A', CurrentMsgArea.InfoFile));
      printopt2(39, 'O. Posting type   ', PostingType(CurrentMsgArea), 'T. Limits - Max#   ',
        aonoff(CurrentMsgArea.MaxMsgs = $FFFF, 'Unlimited',
          cstrl(CurrentMsgArea.MaxMsgs)) + ' messages');
      case CurrentMsgArea.Anonymous of
        1: Text := 'No';
        2: Text := 'Yes';
        3: Text := 'Forced';
        4: Text := 'Dear Abby';
        5: Text := 'Any Name';
      end;
      printopt2(39, 'P. Anonymous      ', Text, 'U. Limits - Age    ',
        aonoff(CurrentMsgArea.MaxDays = $FFFF, 'Unlimited',
          cstrl(CurrentMsgArea.MaxDays)) + ' days');
    end;
    nl;
    lprompt('`09Edit menu (?=Help) : `0B');
    onek(Key, #13'?[]JQABCDEFGHIKLMNOPRSTU');
    nl;
    case Key of
      'A': input('`09Enter description: `0E', CurrentMsgArea.Name, 40, 0, 2);
      'B': if Index <> 0 then
           begin
             Text := CurrentMsgArea.FileName;
             inputset('`09Enter area filename: `1F', Text, 8,
               ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
             if (Text <> '') and (Text <> CurrentMsgArea.FileName) then
               if FindAreaIdx(Text, True, False) >= 0 then
                 pausemsg('Message area already exists with same filename.')
               else
               begin
                 DeleteAreaIdx(CurrentMsgArea.FileName, True);
                 AddAreaIdx(Text, True, Index);
                 if CurrentMsgArea.FileName <> '' then
                   if pynq('`0CRename old files? [~&Y]: `0B', True) then
                     MsgRename(CurrentMsgArea.FileName, Text);
                 CurrentMsgArea.FileName := Text;
                 if CurrentMsgArea.QWKIndex = 0 then
                 begin
                   nl;
                   sprompt('Creating QWK-Index number . . . ');
                   NextQWKNumber(CurrentMsgArea.QWKIndex);
                   sprint('Done.');
                 end;
                 AddQWKIdx(CurrentMsgArea.QWKIndex, CurrentMsgArea.FileName);
               end;
           end
           else FixedOptionNotice;
      'D': begin
             sprint('Changing the existing format of a message area will result in the loss');
             sprint('of all the messages that are in that area.');
             nl;
             lprompt('`09Select (J)AM or (S)quish: `0B');
             onek(Choice, 'SJ'#13);
             case Choice of
               'S': CurrentMsgArea.MBFormat := 2;
               'J': CurrentMsgArea.MBFormat := 1;
             end;
             CurrentMsgArea.Anonymous := 1;
           end;
      'E': if Index <> 0 then
           begin
             lprompt('`09Select (L)ocal, (N)etmail or (E)chomail, (I)nternet Email or news(G)roup: `0B');
             onek(Choice, 'LNEGI'#13);
             case Choice of
               'L': begin
                      CurrentMsgArea.MBType := 1;
                      CurrentMsgArea.MBPost := 1;
                      CurrentMsgArea.MStatus := CurrentMsgArea.MStatus -
                        [mbrealname, mbansi, mb8bit, mbstrip, mbaddtear, mbnocredit, mbinternet, mbstripcolour];
                    end;
               'N', 'I': begin
                      CurrentMsgArea.Addr := 0;
                      CurrentMsgArea.MBType := 2;
                      CurrentMsgArea.MBPost := 2;
                      CurrentMsgArea.Anonymous := 1;
                      CurrentMsgArea.MStatus := CurrentMsgArea.MStatus + [mbrealname, mbansi, mb8bit] -
                        [mbstrip, mbaddtear, mbinternet, mbstripcolour];
                      if Choice = 'I' then Include(CurrentMsgArea.MStatus, mbinternet);
                      if nstrip in NetworkSettings.Flags then Include(CurrentMsgArea.MStatus, mbstrip);
                      if nstripcolour in NetworkSettings.Flags then Include(CurrentMsgArea.MStatus, mbstripcolour);
                      if naddtear in NetworkSettings.Flags then Include(CurrentMsgArea.MStatus, mbaddtear);
                    end;
               'G', 'E': begin
                      CurrentMsgArea.Addr := 1;
                      CurrentMsgArea.MBType := 3;
                      CurrentMsgArea.MBPost := 1;
                      CurrentMsgArea.Anonymous := 1;
                      CurrentMsgArea.MStatus := CurrentMsgArea.MStatus + [mbrealname, mbansi, mb8bit, mbaddtear] -
                        [mbstrip, mbnocredit, mbinternet, mbfattach, mbstripcolour];
                      if Choice = 'G' then Include(CurrentMsgArea.MStatus, mbinternet);
                      if nstrip in NetworkSettings.Flags then Include(CurrentMsgArea.MStatus, mbstrip);
                      if nstripcolour in NetworkSettings.Flags then Include(CurrentMsgArea.MStatus, mbstripcolour);
                    end;
             end;
           end
           else FixedOptionNotice;
      'C': begin
             Text := CurrentMsgArea.MsgPath;
             DefaultPath := Config.MsgPath;
             sprint('Default message path: ' + qstr(DefaultPath));
             if pynq('`0CUse default message path? [~&Y]: `0B', False) then
             begin
               CurrentMsgArea.MsgPath := DefaultPath;
               if not existdir(CurrentMsgArea.MsgPath) then
               begin
                 nl;
                 if pynq('`0CDirectory does not exist, create it now? [~&Y]: `0B', True) then
                   if not mkpath(CurrentMsgArea.MsgPath) then
                     pausemsg('Could not create directory, please check for errors.');
               end;
             end
             else
             begin
               nl;
               inputpath('`09Enter message storage path: `1F', CurrentMsgArea.MsgPath, 40, True);
             end;
             if (Text <> '') and (Text <> CurrentMsgArea.MsgPath) then
               MsgMove(Text, CurrentMsgArea.MsgPath);
           end;
      'F': inputdefault('`07Enter reading ACS:~SM`09:`1F', CurrentMsgArea.ReadACS);
      'G': inputdefault('`07Enter posting ACS:~SM`09:`1F', CurrentMsgArea.PostACS);
      'H': inputdefault('`07Enter message SysOp ACS:~SM`09:`1F', CurrentMsgArea.SysOpACS);
      'I': begin
             sprint('`07Uploaded QWK mail packets are checked for the correct FROM name for all users.');
             sprint('Various networks use the QWK mail format to distribute mail, which results in');
             sprint('the message FROM names being different than the user account.  QWK packets from');
             sprint('accounts with network ACS will not be checked for name validity.  This option');
             sprint('is not recommended for general access!');
             nl;
             inputdefault('Enter network ACS:~SM`09:`1F', CurrentMsgArea.NetACS);
           end;
      'K': repeat
             printopt('1. Kludge line : ',
               mln(colorname(CurrentMsgArea.Kludge_Color), 25) +
               colorcode(CurrentMsgArea.Kludge_Color) + '@PID:Telegard ' + BBSVersionText);
             printopt('2. Quoted line : ',
               mln(colorname(CurrentMsgArea.Quote_Color), 25) +
               colorcode(CurrentMsgArea.Quote_Color) + ' > Quoted text');
             printopt('3. Text line   : ',
               mln(colorname(CurrentMsgArea.Text_Color), 25) +
               colorcode(CurrentMsgArea.Text_Color) + 'Regular text');
             printopt('4. Tear line   : ',
               mln(colorname(CurrentMsgArea.Tear_Color), 25) +
               colorcode(CurrentMsgArea.Tear_Color) + '---');
             printopt('5. Origin line : ',
               mln(colorname(CurrentMsgArea.Origin_Color), 25) +
               colorcode(CurrentMsgArea.Origin_Color) + ' * Origin: XXXXX (999:999/999)');
             getselection(Choice, '12345Q'#13);
             case Choice of
               '1': inputcolor('`07Enter kludge line colour:', CurrentMsgArea.Kludge_Color);
               '2': inputcolor('`07Enter quoted line colour:', CurrentMsgArea.Quote_Color);
               '3': inputcolor('`07Enter text line colour:', CurrentMsgArea.Text_Color);
               '4': inputcolor('`07Enter tear line colour:', CurrentMsgArea.Tear_Color);
               '5': inputcolor('`07Enter origin line colour:', CurrentMsgArea.Origin_Color);
             end;
             nl;
           until (Choice = 'Q') or HangUp;
      'L': if CurrentMsgArea.MBType <> 1 then
           begin
             if pynq('`0CUse default origin line? [~&Y]: `0B', False) then
               CurrentMsgArea.Origin := NetworkSettings.Origin
             else input('~SM`09Enter new origin line: `1F', CurrentMsgArea.Origin, 50, 0, 0);
           end
           else FixedOptionNotice;
      'M': case CurrentMsgArea.MBType of
             1: FixedOptionNotice;
             3: getaddr(CurrentMsgArea.Addr);
             2: if pynq('`0CUse AKA matching? [~&Y]: `0B', True) then
                  CurrentMsgArea.Addr := 0
                else getaddr(CurrentMsgArea.Addr);
           end;
      'N': begin
             Text := #13'Q?A8CP';
             if CurrentMsgArea.MBType <> 3 then Text := Text + 'F';
             if Index <> 0 then
             begin
               Text := Text + 'RV';
               if CurrentMsgArea.MBType <> 1 then Text := Text + 'ST';
               if CurrentMsgArea.MBType = 2 then Text := Text + 'N';
             end;
             repeat
               lprompt('`09Toggle flags?  ?=Help <ENTER>=Quit  [' +
                 MessageFlags(CurrentMsgArea) + ']: `0B');
               onek(Choice, Text);
               case Choice of
                 '?': begin
                        nl;
                        keyprompt(26, 11, 'Real names required', 'Strip message codes');
                        keyprompt(26, 11, 'Visible to all users', 'CStrip colour codes');
                        keyprompt(26, 11, 'File attaches permitted', 'AFilter ANSI');
                        keyprompt(26, 11, 'Netmail credits not used', '8Filter 8-bit ASCII');
                        keyprompt(26, 11, 'Public stats not updated', 'TAdd tear/origin lines');
                        nl;
                        sprint('Note: Some flags are not available for certain area formats/types.');
                        nl;
                      end;
                 'N': if mbnocredit in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mbnocredit)
                      else Include(CurrentMsgArea.MStatus, mbnocredit);
                 'P': if mbnopubstat in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mbnopubstat)
                      else Include(CurrentMsgArea.MStatus, mbnopubstat);
                 'R': if mbrealname in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mbrealname)
                      else Include(CurrentMsgArea.MStatus, mbrealname);
                 'V': if mbvisible in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mbvisible)
                      else Include(CurrentMsgArea.MStatus, mbvisible);
                 '8': if mb8bit in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mb8bit)
                      else Include(CurrentMsgArea.MStatus, mb8bit);
                 'A': if mbansi in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mbansi)
                      else Include(CurrentMsgArea.MStatus, mbansi);
                 'F': if mbfattach in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mbfattach)
                      else Include(CurrentMsgArea.MStatus, mbfattach);
                 'S': if mbstrip in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mbstrip)
                      else Include(CurrentMsgArea.MStatus, mbstrip);
                 'T': if mbaddtear in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mbaddtear)
                      else Include(CurrentMsgArea.MStatus, mbaddtear);
                 'C': if mbstripcolour in CurrentMsgArea.MStatus then
                        Exclude(CurrentMsgArea.MStatus, mbstripcolour)
                      else Include(CurrentMsgArea.MStatus, mbstripcolour);
               end;
             until (Choice = #13) or HangUp;
           end;
      'O': if Index <> 0 then
           begin
             case CurrentMsgArea.MBPost of
               1: CurrentMsgArea.MBPost := 2;
               2: CurrentMsgArea.MBPost := 3;
               3: CurrentMsgArea.MBPost := 1;
             end;
           end
           else FixedOptionNotice;
      'P': if CurrentMsgArea.MBType <> 2 then
           begin
             keyprompt(40, 11, 'Yes, anonymous allowed, selectively', '');
             keyprompt(40, 11, 'No, anonymous not allowed', '');
             keyprompt(40, 11, 'Forced anonymous', '');
             keyprompt(40, 11, 'Dear Abby', '');
             keyprompt(40, 11, 'Any Name', '');
             nl;
             lprompt('`09New anonymous type (YNFDA) : `0B');
             onek(Choice, 'QYNFDA'#13);
             case Choice of
               'Y': CurrentMsgArea.Anonymous := 2;
               'N': CurrentMsgArea.Anonymous := 1;
               'F': CurrentMsgArea.Anonymous := 3;
               'D': CurrentMsgArea.Anonymous := 4;
               'A': CurrentMsgArea.Anonymous := 5;
             end;
           end
           else FixedOptionNotice;
      'R': CurrentMsgArea.ScanType := (CurrentMsgArea.ScanType + 1) mod 3;
      'S': inputset('`09Enter info filename: `1F', CurrentMsgArea.InfoFile, 8,
             ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
      'T': if pynq('`0CSet limit for maximum number of messages? [~&Y]: `0B', True) then
             inw('`09Enter maximum messages (0-65534): `1F', Integer(CurrentMsgArea.MaxMsgs), 0, Integer($FFFE))
           else CurrentMsgArea.MaxMsgs := $FFFF;
      'U': if pynq('`0CSet limit for maximum age of messages? [~&Y]: `0B', True) then
             inw('`09Enter maximum age in days (0-65534): `1F', Integer(CurrentMsgArea.MaxDays), 0, Integer($FFFE))
           else CurrentMsgArea.MaxDays := $FFFF;
      '[': if Index > 0 then
           begin
             OpenFile(MsgAreaFile, 66, SizeOf(MAreaRec));
             Seek(MsgAreaFile, Index);
             Write(MsgAreaFile, CurrentMsgArea);
             Dec(Index);
             Seek(MsgAreaFile, Index);
             Read(MsgAreaFile, CurrentMsgArea);
             Close(MsgAreaFile);
           end
           else Key := ' ';
      ']': if Index < numboards - 1 then
           begin
             OpenFile(MsgAreaFile, 66, SizeOf(MAreaRec));
             Seek(MsgAreaFile, Index);
             Write(MsgAreaFile, CurrentMsgArea);
             Inc(Index);
             Seek(MsgAreaFile, Index);
             Read(MsgAreaFile, CurrentMsgArea);
             Close(MsgAreaFile);
           end
           else Key := ' ';
      'J': begin
             OpenFile(MsgAreaFile, 65, SizeOf(MAreaRec));
             Seek(MsgAreaFile, Index);
             Write(MsgAreaFile, CurrentMsgArea);
             Close(MsgAreaFile);
             if inwq('`09Jump to which area (~&1-~&2): `0B', Index, 0, numboards - 1) then
             begin
               OpenFile(MsgAreaFile, 64, SizeOf(MAreaRec));
               Seek(MsgAreaFile, Index);
               Read(MsgAreaFile, CurrentMsgArea);
               Close(MsgAreaFile);
             end
             else Key := ' ';
           end;
      'Q': begin
             OpenFile(MsgAreaFile, 65, SizeOf(MAreaRec));
             Seek(MsgAreaFile, Index);
             Write(MsgAreaFile, CurrentMsgArea);
             Close(MsgAreaFile);
           end;
      '?': begin
             keyprompt(17, 11, #13'Redisplay', '#Modify Item');
             keyprompt(17, 11, '[Previous Area', ']Next Area');
             keyprompt(17, 11, 'Jump to Area', 'Quit');
           end;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Access TGMAREA.NOW. }
procedure boardedit;
var
  DisplayMode: Byte;  { Display mode for boardedit }
  Key: Char;  { Key for boardedit }
  SavedPause, Reserved: Byte;  { Saved pause and reserved for boardedit }
  First, Found: Integer;  { First and found for boardedit }
  Other, Index: Word;  { Other and index for boardedit }
  Text: String;  { Text from qstr }
begin
  DisplayMode := 1;
  MessageAreasChanged := False;
  Key := #0;
  SavedPause := pausemode;
  First := 0;
  repeat
    pausemode := 3;
    if Key <> '?' then
    begin
      sysophead('Message Area Manager');
      case DisplayMode of
        1: begin
             sprint('`09Num   Description                 Tag      Format Area Type Stats Ctrl-Flags');
             sprint('----- --------------------------- -------- ------ --------- ----- -----------');
           end;
        2: begin
             sprint('`09Num   Description                 Area Name');
             sprint('----- --------------------------- ------------------------------------------');
           end;
        3: begin
             sprint('`09Num   Description                 Read ACS             Post ACS');
             sprint('----- --------------------------- -------------------- ---------------------');
           end;
        4: begin
             sprint('`09Num   Description                 SysOp ACS            Network ACS');
             sprint('----- --------------------------- -------------------- ---------------------');
           end;
        5: begin
             sprint('`09Num   Description                 Origin Line                    Address');
             sprint('----- --------------------------- ------------------------------ ------------');
           end;
        6: begin
             sprint('`09Num   Description                 Colours                     Scan Infofile');
             sprint('----- --------------------------- --------------------------- ---- --------');
           end;
        7: begin
             sprint('`09Num   Description                 Days  Msgs  Creation Date');
             sprint('----- --------------------------- ----- ----- --------------');
           end;
      end;
      Index := First;
      abort := False;
      while (Index < numboards) and (not abort) and (not HangUp) do
      begin
        OpenFile(MsgAreaFile, 64, SizeOf(MAreaRec));
        Seek(MsgAreaFile, Index);
        Read(MsgAreaFile, CurrentMsgArea);
        Close(MsgAreaFile);
        case DisplayMode of
          1: begin
               case CurrentMsgArea.MBPost of
                 1: Text := 'P-/';
                 2: Text := '-R/';
                 3: Text := 'PR/';
               end;
               case CurrentMsgArea.Anonymous of
                 1: Text := Text + 'N-';
                 2: Text := Text + 'Y-';
                 3: Text := Text + 'FA';
                 4: Text := Text + 'DA';
                 5: Text := Text + '??';
               end;
               print('`0B' + mln(cstrl(Index), 5) +
                 ' `0E' + mln(CurrentMsgArea.Name, 27) +
                 ' `0B' + mln(CurrentMsgArea.FileName, 8) +
                 ' `0A' + mln(msgformat(CurrentMsgArea.MBFormat), 6) +
                 ' ' + mln(MessageAreaType(Index, CurrentMsgArea), 9) +
                 ' `09' + mln(Text, 5) + ' ' + MessageFlags(CurrentMsgArea));
             end;
          2: begin
               Text := qstr(CurrentMsgArea.MsgPath + CurrentMsgArea.FileName);
               print('`0B' + mln(cstrl(Index), 5) +
                 ' `0E' + mln(CurrentMsgArea.Name, 27) + ' `0B' + Text);
             end;
          3: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentMsgArea.Name, 27) +
               ' `0B' + mln(CurrentMsgArea.ReadACS, 20) +
               ' ' + mln(CurrentMsgArea.PostACS, 20));
          4: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentMsgArea.Name, 27) +
               ' `0B' + mln(CurrentMsgArea.SysOpACS, 20) +
               ' ' + mln(CurrentMsgArea.NetACS, 20));
          5: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentMsgArea.Name, 27) +
               ' `0B' + mln(aonoff(CurrentMsgArea.MBType <> 1,
                 CurrentMsgArea.Origin, '`0EN/A'), 30) +
               ' `0B' + mln(aonoff(CurrentMsgArea.MBType <> 1,
                 AreaNetworkAddress, '`0EN/A'), 12));
          6: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentMsgArea.Name, 27) +
               ' `0B' + mln('K(' + cstrl(CurrentMsgArea.Kludge_Color) + ')', 6) +
               ' ' + mln('Q(' + cstrl(CurrentMsgArea.Quote_Color) + ')', 6) +
               ' ' + mln('T(' + cstrl(CurrentMsgArea.Tear_Color) + ')', 6) +
               ' ' + mln('O(' + cstrl(CurrentMsgArea.Origin_Color) + ')', 6) +
               ' ' + mln(aonoff(CurrentMsgArea.ScanType = 0, 'On',
                 aonoff(CurrentMsgArea.ScanType = 1, 'Off', 'Mand')), 4) +
               ' `0A' + mln(CurrentMsgArea.InfoFile, 8));
          7: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentMsgArea.Name, 27) +
               ' `0C' + mln(cstrl(CurrentMsgArea.MaxDays), 5) +
               ' ' + mln(cstrl(CurrentMsgArea.MaxMsgs), 5) +
               ' `0A' + unix2ufmt(CurrentMsgArea.CreateDate) +
               ' ' + FormatTimeStamp('%h:%n', CurrentMsgArea.CreateDate));
        end;
        Inc(Index);
        if ThisUser.PageLen - 3 <= lil then Break;
      end;
    end;
    pausemode := SavedPause;
    nl;
    lprompt('`09Message area manager ([,]=Prev/Next,?=Help) : `0B');
    onek(Key, 'QCDIMPST?[]'#13);
    nl;
    case Key of
      '?': begin
             keyprompt(17, 11, #13'Redisplay', 'Quit');
             keyprompt(17, 11, '[Prev page', ']Next page');
             keyprompt(17, 11, 'Copy area', 'Delete area');
             keyprompt(17, 11, 'Insert area', 'Modify area');
             keyprompt(17, 11, 'Position area', 'Search for area');
             keyprompt(17, 11, 'Toggle display', '');
           end;
      '[': begin
             First := First - ThisUser.PageLen + 8;
             if First < 0 then First := 0;
           end;
      ']': if ThisUser.PageLen + First - 8 < numboards then
             First := ThisUser.PageLen + First - 8;
      'Q': begin
             OpenFile(MsgAreaFile, 16, SizeOf(MAreaRec));
             while (Key = 'Q') and (not Eof(MsgAreaFile)) do
             begin
               Read(MsgAreaFile, CurrentMsgArea);
               if CurrentMsgArea.FileName = '' then
               begin
                 pausemsg('`0CFilename for ' + CurrentMsgArea.Name + '`0C is blank!');
                 Key := '!';
               end;
             end;
             Close(MsgAreaFile);
           end;
      'C': if inwq('`09Copy which area (~&1-~&2): `1F', Index, 0, numboards - 1) then
             if inwq('`09Insert before which area (~&1-~&2): `1F', Other, 1, numboards) then
               CopyMessageArea(Index, Other);
      'D': if numboards > 1 then
             if inwq('`09Delete which area (~&1-~&2): `1F', Index, 1, numboards - 1) then
               DeleteMessageArea(Index);
      'I': if inwq('`09Insert before which area (~&1-~&2): `1F', Index, 1, numboards) then
             if inwq('`09Insert how many areas (1-~&2)? [1]: `1F', Other, 0, 999) then
               InsertMessageAreas(Index, Other)
             else InsertMessageAreas(Index, 1);
      'M': if inwq('`09Modify which area (~&1-~&2): `1F', Index, 0, numboards - 1) then
             EditMessageArea(Index);
      'P': if inwq('`09Move which area (~&1-~&2): `1F', Index, 1, numboards - 1) then
             if inwq('`09Move before which area (~&1-~&2): `1F', Other, 1, numboards) then
               if (Other <> Index) and (Index + 1 <> Other) then
                 MoveMessageArea(Index, Other);
      'S': begin
             Text := '';
             inputset('`09Enter filename of message area for search: `1F', Text, 8,
               ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
             if Text <> '' then
             begin
               Found := FindAreaIdx(Text, True, False);
               if Found >= 0 then EditMessageArea(Found)
               else pausemsg('`0CMessage area with filename "' + Text + '" not found.');
             end;
           end;
      'T': DisplayMode := DisplayMode mod 7 + 1;
    end;
  until (Key = 'Q') or HangUp;
  if MessageAreasChanged then makesem('TGMAREA.NOW');
  newcomptables;
  readboard := -1;
  loadboard(board);
end;

end.
