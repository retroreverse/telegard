unit SYSOP1;

{ External interfaces verified at the SYSOP2 call sites. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

procedure ExportProtocol(Tag: Char);
procedure ImportProtocol(Tag: Char);
procedure TransferProtocolDefinition(Tag: Char);
procedure EditProtocol(Tag: Char);
procedure exproedit;

implementation

uses
  LANGEDIT, Common, ProtList, Sysop21, Common3, DosFile, DefImprt;

{ Export protocol and update FileName. }
procedure ExportProtocol(Tag: Char);
var
  FileName: String[10];  { File name for ExportProtocol }
  F: Text;  { File opened using Config.DataPath }
  Index: Integer;  { Index into ULCode }
begin
  nl;
  FileName := 'EXPORT';
  inputset('`09Enter .PDF filename for export: `1F', FileName, 8,
    ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if FileName <> '' then
  begin
    Assign(F, Config.DataPath + FileName + '.PDF');
    OpenFile(F, -1, 0);
    if IOResult > 0 then Rewrite(F)
    else Append(F);
    nl;
    sprompt('Exporting to ' + FileName + '.PDF file . . . `0B');
    WriteLn(F, 'PROTOCOL    ' + Protocol.Desc);
    WriteLn(F, 'BATCH       ' + aonoff(Protocol.Batch, 'Y', 'N'));
    if Protocol.Batch then WriteLn(F, 'BIDIRECT    ' + aonoff(Protocol.Bidirec, 'Y', 'N'));
    WriteLn(F, 'UPLOAD      ' + Protocol.ULCmd);
    WriteLn(F, 'DOWNLOAD    ' + Protocol.DLCmd);
    for Index := 1 to 3 do
      if Protocol.ULCode[Index] <> '' then
        WriteLn(F, 'ULCODE' + mn(Index, 6) + ' ' + Protocol.ULCode[Index]);
    for Index := 1 to 3 do
      if Protocol.DLCode[Index] <> '' then
        WriteLn(F, 'DLCODE' + mn(Index, 6) + ' ' + Protocol.DLCode[Index]);
    WriteLn(F, 'ENVIRONMENT ' + Protocol.EnvCmd);
    if Protocol.Batch then
    begin
      WriteLn(F, 'TEMPLOG     ' + Protocol.TempLog);
      WriteLn(F, 'FILELIST    ' + Protocol.FList);
      WriteLn(F, 'LOG_FILE    ' + cstrl(Protocol.LogPF));
      WriteLn(F, 'LOG_RESULT  ' + cstrl(Protocol.LogPR));
    end;
    WriteLn(F, 'SUCCESS     ' + aonoff(Protocol.Success, 'Y', 'N'));
    WriteLn(F);
    Close(F);
    sprint(' Complete.');
    PauseScr;
  end;
end;

{ Import protocol using *.PDF. }
procedure ImportProtocol(Tag: Char);
var
  Selection, FileName: String[10];  { Selection and file name for ImportProtocol }
  Done: Boolean;  { Signals completion of the loop }
  Index, Count: Integer;  { Index and count for ImportProtocol }
begin
  sysophead('Protocol Definition Files (*.PDF) available:');
  dosdir(Config.DataPath, '*.PDF', False);
  nl;
  FileName := 'TELEGARD';
  inputset('`09Enter .PDF filename to import: `1F', FileName, 8,
    ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if FileName <> '' then
    if exist(Config.DataPath + FileName + '.PDF') then
    begin
      Done := False;
      repeat
        listdefs(FileName + '.PDF', 'PROTOCOL', Count);
        Selection := '';
        inputmain('`09Import protocol definition # (1-' + cstrl(Count) +
          ',?:List,Q:Quit): `0B', Selection, ['0'..'9', '?', 'Q'], 0, 10, 1, 0);
        if (Selection <> '') and (Pos('?', Selection) = 0) then
          if Pos('Q', Selection) <> 0 then Done := True
          else
          begin
            readdef(FileName + '.PDF', 'PROTOCOL', value(Selection), 2, Done);
            if Done then Protocol.Active := True;
          end;
      until Done;
    end
    else pausemsg('Definition file does not exist.');
end;

{ Call lprompt and onek from TransferProtocolDefinition. }
procedure TransferProtocolDefinition(Tag: Char);
var
  Key: Char;  { Key for TransferProtocolDefinition }
begin
  sprint('`07Protocol Definition Files (*.PDF) contain information for default protocol');
  sprint('setups.  You can use one of these .PDF files to import pre-configured');
  sprint('setups for your protocols.  You can also export to .PDF files so that');
  sprint('others can use your working protocol configurations.');
  nl;
  lprompt('`09(E)xport Definition or (I)mport Definition: `0B');
  onek(Key, 'QEI'#13);
  if Key = 'E' then ExportProtocol(Tag)
  else if Key = 'I' then ImportProtocol(Tag);
end;

{ Edit protocol and update ProtoText. }
procedure EditProtocol(Tag: Char);
var
  Key, Adjacent: Char;  { Key and adjacent for EditProtocol }
  Index: Integer;  { Index into ULCode }
  ErrorLevel: Byte;  { Error level from value }
  ProtoText: String[50];  { Proto text for EditProtocol }
begin
  repeat
    LoadProtocol(Tag);
    repeat
      sysophead('Protocol Manager - Protocol ' + Tag);
      printopt('A. Description    : ', Protocol.Desc);
      printopt('B. Active         : ', syn(Protocol.Active));
      printopt('C. ACS            : ', qstr(Protocol.ACS));
      printopt('D. Batch          : ', syn(Protocol.Batch));
      printopt('E. UL command     : ',
        aonoff(Protocol.ULCmd = '', '*Disabled*', qstr(Protocol.ULCmd)));
      printopt('F. DL command     : ',
        aonoff(Protocol.DLCmd = '', '*Disabled*', qstr(Protocol.DLCmd)));
      ProtoText := '';
      if not Protocol.Batch then
      begin
        if Protocol.ULCode[1] = '-1' then ProtoText := 'Ignore'
        else ProtoText := 'Errorlevel ' + Protocol.ULCode[1];
      end
      else
        for Index := 1 to 3 do ProtoText := ProtoText + qstr(Protocol.ULCode[Index]) + ' ';
      printopt('G. UL result code : ', ProtoText);
      ProtoText := '';
      if not Protocol.Batch then
      begin
        if Protocol.DLCode[1] = '-1' then ProtoText := 'Ignore'
        else ProtoText := 'Errorlevel ' + Protocol.DLCode[1];
      end
      else
        for Index := 1 to 3 do ProtoText := ProtoText + qstr(Protocol.DLCode[Index]) + ' ';
      printopt('H. DL result code : ', ProtoText);
      printopt('I. Result type    : ', 'Transfer ' + aonoff(Protocol.Success, 'OK', 'FAILED'));
      printopt('J. Environment    : ', qstr(Protocol.EnvCmd));
      printopt('K. Log filename   : ',
        aonoff(Protocol.Batch, qstr(Protocol.TempLog), '`0EN/A'));
      printopt('L. Log positions  : ',
        aonoff(Protocol.Batch, '`07Filename `0B' + cstrl(Protocol.LogPF) +
          '`07 / Result `0B' + cstrl(Protocol.LogPR), '`0EN/A'));
      printopt('M. Batch command  : ',
        aonoff(Protocol.Batch, qstr(Protocol.FList), '`0EN/A'));
      printopt('N. Bi-directional : ',
        aonoff(Protocol.Batch, syn(Protocol.Bidirec), '`0EN/A'));
      nl;
      sprint('`07!. Protocol Definition Files');
      getselection(Key, 'QABCDEFGHIJKLMN![]'#13);
      case Key of
        ']':
          begin
            Adjacent := Tag;
            SaveProtocol(Tag);
            repeat
              Adjacent := Chr(Ord(Adjacent) + 1);
              if Adjacent > 'Z' then Adjacent := 'A';
              LoadProtocol(Adjacent);
            until (Protocol.Desc <> '') or (Adjacent = Tag);
            Tag := Adjacent;
          end;
        '[':
          begin
            Adjacent := Tag;
            SaveProtocol(Tag);
            repeat
              Adjacent := Chr(Ord(Adjacent) - 1);
              if Adjacent < 'A' then Adjacent := 'Z';
              LoadProtocol(Adjacent);
            until (Protocol.Desc <> '') or (Adjacent = Tag);
            Tag := Adjacent;
          end;
        'A':
          begin
            ProtoText := Protocol.Desc;
            input('`09Enter protocol description: `1F', ProtoText, 25, 0, 0);
            if ProtoText <> '' then Protocol.Desc := ProtoText;
          end;
        '!': TransferProtocolDefinition(Tag);
        'B': Protocol.Active := not Protocol.Active;
        'C': inputdefault('`07Enter protocol ACS:~SM`09:`1F', Protocol.ACS);
        'D': Protocol.Batch := not Protocol.Batch;
        'E': input('`07Enter upload command line:~SM`09:`1F', Protocol.ULCmd, 60, 0, 0);
        'F': input('`07Enter download command line:~SM`09:`1F', Protocol.DLCmd, 60, 0, 0);
        'G':
          if not Protocol.Batch then
          begin
            if pynq('`0CIgnore result codes? [~&Y]: `0B', False) then Protocol.ULCode[1] := '-1'
            else
            begin
              ErrorLevel := value(Protocol.ULCode[1]);
              ini('`09Enter errorlevel result code (0-255): `1F', ErrorLevel, 0, 255);
              Protocol.ULCode[1] := cstrl(ErrorLevel);
            end;
          end
          else for Index := 1 to 3 do
            input('`09Enter result code text (' + cstrl(Index) + '): `1F',
              Protocol.ULCode[Index], 6, 0, 0);
        'H':
          if not Protocol.Batch then
          begin
            if pynq('`0CIgnore result codes? [~&Y]: `0B', False) then Protocol.DLCode[1] := '-1'
            else
            begin
              ErrorLevel := value(Protocol.DLCode[1]);
              ini('`09Enter errorlevel result code (0-255): `1F', ErrorLevel, 0, 255);
              Protocol.DLCode[1] := cstrl(ErrorLevel);
            end;
          end
          else for Index := 1 to 3 do
            input('`09Enter result code text (' + cstrl(Index) + '): `1F',
              Protocol.DLCode[Index], 6, 0, 0);
        'I': Protocol.Success := not Protocol.Success;
        'J': input('`07Enter environment setup command:~SM`09:`1F', Protocol.EnvCmd, 60, 0, 0);
        'K':
          if Protocol.Batch then
            inputset('`09Enter log filename: `1F', Protocol.TempLog, 25,
              ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', ':', '@'..'Z', '\', '^', '_', '{', '}', '~']);
        'L':
          if Protocol.Batch then
          begin
            ini('`09Enter word position of filename in log (0-25): `1F', Protocol.LogPF, 0, 25);
            ini('`09Enter word position of result in log (0-25): `1F', Protocol.LogPR, 0, 25);
          end;
        'M':
          if Protocol.Batch then
            inputset('`07Enter protocol command for batch transfer listing: `1F', Protocol.FList, 5,
              ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', ':', '@'..'Z', '\', '^', '_', '{', '}', '~']);
        'N': if Protocol.Batch then Protocol.Bidirec := not Protocol.Bidirec;
        'Q': SaveProtocol(Tag);
      end;
    until ((Key = 'Q') or HangUp) or (Key = ']') or (Key = '[');
  until HangUp or (Key = 'Q');
end;

{ Update Key and Tag during exproedit. }
procedure exproedit;
var
  Key, Tag, Destination, Reserved: Char;  { Key, tag, destination and reserved for exproedit }
  Index: Integer;  { Index for exproedit }

  { Call aonoff for exproedit. }
  function ProtocolFlags: String;
  begin
    ProtocolFlags := aonoff(Protocol.Active, '@', '-') +
                     aonoff(Protocol.Batch, 'B', '-') +
                     aonoff(Protocol.Bidirec, '2', '-');
  end;

begin
  Key := ' ';
  while (Key <> 'Q') and not HangUp do
    repeat
      if Key <> '?' then
      begin
        sysophead('Protocol Manager');
        sprint('`09Tag Description               Fl  ACS');
        sprint('--- ------------------------- --- ----------------------------------------');
        for Tag := 'A' to 'Z' do
        begin
          LoadProtocol(Tag);
          if Protocol.Desc <> '' then
            sprint('`0B ' + Tag + '  `0E' + mln(Protocol.Desc, 25) +
                           ' `07' + ProtocolFlags + ' `0B' + Protocol.ACS);
        end;
      end;
      nl;
      lprompt('`09Protocol manager (?=Help) : `0B');
      onek(Key, 'Q?IDCM'#13);
      nl;
      case Key of
        '?':
          begin
            keyprompt(16, 11, #13'Redisplay', 'Quit');
            keyprompt(16, 11, 'Copy protocol', 'Delete protocol');
            keyprompt(16, 11, 'Insert protocol', 'Modify protocol');
          end;
        'C':
          begin
            lprompt('`09Copy which protocol (A-Z)? `0B');
            onek(Tag, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'#13);
            if Tag in ['A'..'Z'] then
            begin
              LoadProtocol(Tag);
              if Protocol.Desc = '' then pausemsg('`0CProtocol does not exist.')
              else
              begin
                lprompt('`09Copy to which protocol (A-Z)? `0B');
                onek(Destination, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'#13);
                if Destination in ['A'..'Z'] then
                begin
                  LoadProtocol(Destination);
                  if Protocol.Desc <> '' then pausemsg('`0CProtocol already exists.')
                  else
                  begin
                    LoadProtocol(Tag);
                    SaveProtocol(Destination);
                  end;
                end;
              end;
            end;
          end;
        'D':
          begin
            lprompt('`09Delete which protocol (A-Z)? `0B');
            onek(Tag, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'#13);
            if Tag in ['A'..'Z'] then
            begin
              LoadProtocol(Tag);
              if Protocol.Desc = '' then pausemsg('`0CProtocol does not exist.')
              else
              begin
                nl;
                sprint('`07Selected protocol: `0E' + Protocol.Desc);
                if pynq('`0CDelete this? [~&Y]: `0B', False) then
                begin
                  Protocol.Desc := '';
                  Protocol.Active := False;
                  SaveProtocol(Tag);
                end;
              end;
            end;
          end;
        'I':
          begin
            lprompt('`09Insert which protocol (A-Z)? `0B');
            onek(Tag, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'#13);
            if Tag in ['A'..'Z'] then
            begin
              LoadProtocol(Tag);
              if Protocol.Desc <> '' then pausemsg('`0CProtocol already exists.')
              else
              begin
                FillChar(Protocol, SizeOf(Protocol), 0);
                Protocol.Desc := '<< New Protocol >>';
                Protocol.Success := True;
                if pynq('`0CImport predefined protocol definition? [~&Y]: `0B', False) then
                  ImportProtocol(Tag);
                SaveProtocol(Tag);
              end;
            end;
          end;
        'M':
          begin
            lprompt('`09Modify which protocol (A-Z)? `0B');
            onek(Tag, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'#13);
            if Tag in ['A'..'Z'] then
            begin
              LoadProtocol(Tag);
              if Protocol.Desc = '' then pausemsg('`0CProtocol does not exist.')
              else EditProtocol(Tag);
            end;
          end;
      end;
    until HangUp or (Key = 'Q');
end;

end.
