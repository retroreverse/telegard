unit ArcEdit;

{ Archive manager and .ADF definition editing. }
{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

procedure exportadf(Index: Byte);
procedure importadf(Index: Byte);
procedure adfinfo(Index: Byte);
function intstr(S: String): String;
function disstr(S: String): String;
procedure modifyarchive(Index: Byte);
procedure poarcconfig;

implementation

uses
  SYSOPCFG, Common, Common3, ArcView, DefImprt, DosFile, Sysop21;

{ Append the selected archive definition to a new or existing ADF file. }
procedure exportadf(Index: Byte);
var
  FileName: String[10];  { File name for exportadf }
  F: Text;  { File opened using Config.DataPath }
begin
  loadarc(Index);
  nl;
  FileName := 'EXPORT';
  inputset('`09Enter .ADF filename for export: `1F', FileName, 8,
    ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if FileName <> '' then
  begin
    Assign(F, Config.DataPath + FileName + '.ADF');
    OpenFile(F, -1, 0);
    if IOResult > 0 then Rewrite(F)
    else Append(F);
    nl;
    sprompt('`07Exporting to ' + FileName + '.ADF file . . . `0B');
    Writeln(F, 'ARCHIVE    ' + Archive.Description);
    Writeln(F, 'EXTENSION  ' + Archive.Extension);
    Writeln(F, 'COMPRESS   ', Archive.Compress);
    Writeln(F, 'DECOMPRESS ', Archive.Decompress);
    Writeln(F, 'TEST       ', Archive.Test);
    Writeln(F, 'VIEW       ', Archive.View);
    if Archive.ViewCapture then Writeln(F, 'CAPTURE');
    Writeln(F, 'COMMENT    ', Archive.Comment);
    Writeln(F, 'SUCCESS    ' + cstrl(Archive.Success));
    Writeln(F);
    Close(F);
    sprint(' Complete.');
    PauseScr;
  end;
end;

{ Read archive settings from an ADF definition. }
procedure importadf(Index: Byte);
var
  Selection, FileName: String[10];  { Selection and file name for importadf }
  Done: Boolean;  { Signals completion of the loop }
  Count: Integer;  { Count for importadf }
begin
  sysophead('Archive Definition Files (*.ADF) available:');
  dosdir(Config.DataPath, '*.ADF', False);
  nl;
  FileName := 'TELEGARD';
  inputset('`09Enter .ADF filename to import: `1F', FileName, 8,
    ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if FileName <> '' then
    if exist(Config.DataPath + FileName + '.ADF') then
    begin
      Done := False;
      repeat
        listdefs(FileName + '.ADF', 'ARCHIVE', Count);
        Selection := '';
        inputmain('`09Import archive definition # (1-' + cstrl(Count) +
          ',?:List,Q:Quit): `0B', Selection, ['0'..'9', '?', 'Q'], 0, 10, 1, 0);
        if (Selection <> '') and (Pos('?', Selection) = 0) then
          if Pos('Q', Selection) <> 0 then Done := True
          else
          begin
            readdef(FileName + '.ADF', 'ARCHIVE', value(Selection), 1, Done);
            if Done then
            begin
              Archive.Active := True;
              savearc(Index);
            end;
          end;
      until Done;
    end
    else pausemsg('Definition file does not exist.');
end;

{ Show the selected archive definition. }
procedure adfinfo(Index: Byte);
var
  Key: Char;  { Key for adfinfo }
begin
  sprint('`07Archive Definition Files (*.ADF) contain information for default archive');
  sprint('setups.  You can use one of these .ADF files to import pre-configured');
  sprint('setups for your archivers.  You can also export to .ADF files so that');
  sprint('others can use your working archive configurations.');
  nl;
  lprompt('`09(E)xport Definition or (I)mport Definition: `0B');
  onek(Key, 'QEI'#13);
  if Key = 'E' then exportadf(Index)
  else if Key = 'I' then importadf(Index);
end;

{ Use the internal archive handler label when no command is configured. }
function intstr(S: String): String;
begin
  intstr := aonoff(S <> '', S, '*Internal*');
end;

{ Show the disabled label for an empty archive command. }
function disstr(S: String): String;
begin
  disstr := aonoff(S <> '', S, '*Disabled*');
end;

{ Edit settings for the selected archive format. }
procedure modifyarchive(Index: Byte);
var
  Key: Char;  { Key for modifyarchive }
  Adjacent: Integer;  { Adjacent for modifyarchive }
  Extension: String[3];  { File name suffix }
begin
  Key := '!';
  loadarc(Index);
  while (Key <> 'Q') and (not HangUp) do
  begin
    Key := '!';
    while (((Key <> 'Q') and (not HangUp)) and (Key <> '[')) and (Key <> ']') do
    begin
      sysophead('Archive Editor - Editing #' + cstrl(Index) + ' of ' + cstrl(10));
      printopt('A. Active          ', syn(Archive.Active));
      printopt('B. Extension       ', Archive.Extension);
      printopt('C. Description     ', Archive.Description);
      printopt('D. Compress        ', disstr(Archive.Compress));
      printopt('E. Decompress      ', disstr(Archive.Decompress));
      printopt('F. Test files      ', disstr(Archive.Test));
      printopt('G. View files      ', intstr(Archive.View));
      printopt('H. View capture    ', yesno(Archive.ViewCapture));
      printopt('I. Add Comment     ', disstr(Archive.Comment));
      printopt('J. Success Level   ', cstrl(Archive.Success));
      nl;
      sprint('`07!. Archive Definition Files');
      getselection(Key, 'Q!ABCDEFGHIJ[]'#13);
      case Key of
        ']':
          begin
            Adjacent := Index;
            savearc(Index);
            repeat
              Inc(Adjacent);
              if Adjacent > 10 then Adjacent := 1;
              loadarc(Adjacent);
            until (Archive.Extension <> '') or (Index = Adjacent);
            Index := Adjacent;
          end;
        '[':
          begin
            Adjacent := Index;
            savearc(Index);
            repeat
              Dec(Adjacent);
              if Adjacent < 1 then Adjacent := 10;
              loadarc(Adjacent);
            until (Archive.Extension <> '') or (Index = Adjacent);
            Index := Adjacent;
          end;
        'A': Archive.Active := not Archive.Active;
        'B':
          begin
            Extension := Archive.Extension;
            input('`09Enter archive extension: `1F', Extension, 3, 1, 0);
            if Extension <> '' then Archive.Extension := Extension;
          end;
        'C': input('`09Enter archive description: `1F', Archive.Description, 50, 0, 0);
        'D': input('`09Enter compress command: `1F', Archive.Compress, 50, 0, 0);
        'E': input('`09Enter decompress command: `1F', Archive.Decompress, 50, 0, 0);
        'F': input('`09Enter test command: `1F', Archive.Test, 50, 0, 0);
        'G': input('`09Enter view command: `1F', Archive.View, 50, 0, 0);
        'H': Archive.ViewCapture := pynq(
          '`0CCapture external viewer output (redirect to file)? [~&Y]: `0B', True);
        'I': input('`09Enter add comment command: `1F', Archive.Comment, 50, 0, 0);
        'J': ini('`09Enter success errorlevel (~&1-~&2): `1F', Archive.Success, 0, 255);
        'Q': savearc(Index);
        '!': adfinfo(Index);
      end;
    end;
  end;
end;

{ Run the archive configuration menu. }
procedure poarcconfig;
var
  I: Integer;
  Destination, Index, Reserved: Byte;  { Destination, index and reserved for poarcconfig }
  Key: Char;  { Key for poarcconfig }
  ReservedAfterKey: Byte;  { Reserved storage }
begin
  OpenFile(ArchiveFile, 64, SizeOf(ArchiveRec));
  Read(ArchiveFile, Archive);
  Close(ArchiveFile);
  Key := ' ';
  while (Key <> 'Q') and (not HangUp) do
    repeat
      if Key <> '?' then
      begin
        sysophead('Archive Manager');
        sprint('`09## Ext Active Description');
        sprint('-- --- ------ --------------------------------------------------');
        for I := 1 to 10 do
        begin
          loadarc(I);
          if Archive.Extension <> '' then
            sprint('`0B' + mn(I, 2) + ' ' +
              mln(Archive.Extension, 3) + ' `0C' +
              mln(syn(Archive.Active), 6) + ' `0E' + Archive.Description);
        end;
      end;
      nl;
      lprompt('`09Archive manager (?=Help) : `0B');
      onek(Key, 'Q?IDCM123'#13);
      nl;
      case Key of
        '?':
          begin
            keyprompt(18, 11, #13'Redisplay', 'Quit');
            keyprompt(18, 11, 'Copy archive', 'Insert archive');
            keyprompt(18, 11, 'Delete archive', 'Modify archive');
          end;
        'C':
          if iniq('`09Copy which archive (~&1-~&2): `0B', Index, 1, 10) then
          begin
            loadarc(Index);
            if Archive.Extension = '' then pausemsg('`0CArchive does not exist.')
            else if iniq('`09Insert at which archive (~&1-~&2): `0B', Destination, 1, 10) then
            begin
              loadarc(Destination);
              if Archive.Extension = '' then
              begin
                loadarc(Index);
                savearc(Destination);
              end
              else pausemsg('`0CArchive already exists.');
            end;
          end;
        'D':
          if iniq('`09Delete which archive (~&1-~&2): `0B', Index, 1, 10) then
          begin
            loadarc(Index);
            if Archive.Extension = '' then pausemsg('`0CArchive does not exist.')
            else
            begin
              nl;
              sprint('`07Selected archive: `0E' + Archive.Extension + ' - ' + Archive.Description);
              if pynq('`0CDelete this? [~&Y]: `0B', False) then
              begin
                FillChar(Archive, SizeOf(Archive), 0);
                savearc(Index);
              end;
            end;
          end;
        'I':
          if iniq('`09Insert which archive (~&1-~&2): `0B', Index, 1, 10) then
          begin
            loadarc(Index);
            if Archive.Extension <> '' then pausemsg('`0CArchive already exists.')
            else
            begin
              FillChar(Archive, SizeOf(Archive), 0);
              Archive.Extension := 'NEW';
              Archive.Description := '<< New Archive >>';
              if pynq('`0CImport predefined archive definition? [~&Y]: `0B', False) then
                importadf(Index);
              savearc(Index);
            end;
          end;
        'M':
          if iniq('`09Modify which archive (~&1-~&2): `0B', Index, 1, 10) then
          begin
            loadarc(Index);
            if Archive.Extension = '' then pausemsg('`0CArchive does not exist.')
            else modifyarchive(Index);
          end;
      end;
    until (Key = 'Q') or HangUp;
end;

end.
