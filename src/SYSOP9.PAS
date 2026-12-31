{ Download board settings and file maintenance. }
unit SYSOP9;

{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

uses Common;

const
  DiskTypeNames: array[0..5] of String[13] =
    ('Invalid Drive', 'Floppy', 'Harddisk', 'CD-ROM', 'Network', 'Audio CD');

var
  FileAreasChanged: Boolean;  { File areas changed flag }

function flagstate(Area: FAreaRec): String;
procedure killfbfiles;
procedure dlbei(Index, Count: Integer);
procedure fbase_ins(Source, Destination: Integer);
procedure dlbed(Index: Integer);
procedure dlbep(Source, Destination: Integer);
procedure dlbem(Index: Integer);
procedure dlboardedit;

implementation

uses
  SYSOP6, FileUtil, Logon2, Common3, Sysop21, DosFile, FileCopy, ArcView;

{ Return Flags. }
function flagstate(Area: FAreaRec): String;
var
  Flags: String[4];  { Flags for flagstate }
begin
  Flags := '';
  if fbusegifspecs in Area.FStatus then Flags := Flags + 'G'
  else Flags := Flags + '-';
  if fbnoratio in Area.FStatus then Flags := Flags + 'N'
  else Flags := Flags + '-';
  if fbcdrom in Area.FStatus then Flags := Flags + 'C'
  else Flags := Flags + '-';
  if fbvisible in Area.FStatus then Flags := Flags + 'V'
  else Flags := Flags + '-';
  flagstate := Flags;
end;

{ Call kill from killfbfiles. }
procedure killfbfiles;
begin
  kill(fbpath + CurrentFileArea.FileName + '.FB');
  kill(fbpath + CurrentFileArea.FileName + '.FBE');
  kill(fbpath + CurrentFileArea.FileName + '.FSI');
end;

{ Access FILES.IDX. }
procedure dlbei(Index, Count: Integer);
var
  I: Integer;
  IndexFile: file of FileIdxRec;  { File opened using Config.DataPath }
  Entry: FileIdxRec;  { Data read from IndexFile }
  Reserved: array[1..140] of Byte; { Original frame space. }
begin
  if Count <> 0 then
  begin
    if Count <> 1 then syslog('* Inserted ' + cstrl(Count) + ' new file areas')
    else syslog('* Inserted 1 new file area');
    nl;
    for I := maxulb - 1 downto Index do
    begin
      OpenFile(FileAreaFile, 18, SizeOf(FAreaRec));
      Seek(FileAreaFile, I);
      Read(FileAreaFile, CurrentFileArea);
      Seek(FileAreaFile, (I + 1) + (Count - 1));
      Write(FileAreaFile, CurrentFileArea);
      Close(FileAreaFile);
    end;
    sprint('`07Updating file area index (FAREAS.IDX) . . . ');
    ShiftAreaIdx(Index, Count, False);
    sprint('`07Updating files index (FILES.IDX) . . . ');
    Assign(IndexFile, Config.DataPath + 'FILES.IDX');
    OpenFile(IndexFile, 66, SizeOf(FileIdxRec));
    Seek(IndexFile, 1);
    while not Eof(IndexFile) do
    begin
      Read(IndexFile, Entry);
      if Entry.FileBase >= Index then
      begin
        Entry.FileBase := Entry.FileBase + Count;
        Seek(IndexFile, FilePos(IndexFile) - 1);
        Write(IndexFile, Entry);
      end;
    end;
    Close(IndexFile);
    FillChar(CurrentFileArea, SizeOf(FAreaRec), 0);
    CurrentFileArea.Desc := '<< New File Area >>';
    CurrentFileArea.Path := StartDir + '\FILES\';
    CurrentFileArea.FilePath := Config.FilePath;
    CurrentFileArea.SysOpACS := 's255xL';
    CurrentFileArea.ListACS := '^';
    CurrentFileArea.NameACS := 's50';
    CurrentFileArea.ULACS := '^';
    CurrentFileArea.DLACS := '^';
    CurrentFileArea.ScanType := 0;
    CurrentFileArea.CreateDate := ltime;
    OpenFile(FileAreaFile, 17, SizeOf(FAreaRec));
    for I := 1 to Count do
    begin
      Seek(FileAreaFile, I - 1 + Index);
      Write(FileAreaFile, CurrentFileArea);
    end;
    Close(FileAreaFile);
    Inc(maxulb, Count);
    FileAreasChanged := True;
  end;
end;
{ Access FILES.IDX. }
procedure fbase_ins(Source, Destination: Integer);
var
  I: Integer;
  IndexFile: file of FileIdxRec;  { File opened using Config.DataPath }
  Entry: FileIdxRec;  { Data read from IndexFile }
begin
  syslog('* Inserted new file area (copied)');
  OpenFile(FileAreaFile, 18, SizeOf(FAreaRec));
  for I := maxulb - 1 downto Destination do
  begin
    Seek(FileAreaFile, I);
    Read(FileAreaFile, CurrentFileArea);
    Seek(FileAreaFile, I + 1);
    Write(FileAreaFile, CurrentFileArea);
  end;
  nl;
  sprint('`07Updating file area index (FAREAS.IDX) . . . ');
  ShiftAreaIdx(Destination, 1, False);
  sprint('`07Updating files index (FILES.IDX) . . . ');
  Assign(IndexFile, Config.DataPath + 'FILES.IDX');
  OpenFile(IndexFile, 66, SizeOf(FileIdxRec));
  Seek(IndexFile, 1);
  while not Eof(IndexFile) do
  begin
    Read(IndexFile, Entry);
    if Entry.FileBase >= Destination then
    begin
      Inc(Entry.FileBase);
      Seek(IndexFile, FilePos(IndexFile) - 1);
      Write(IndexFile, Entry);
    end;
  end;
  Close(IndexFile);
  if Destination < Source then Inc(Source);
  Seek(FileAreaFile, Source);
  Read(FileAreaFile, CurrentFileArea);
  Seek(FileAreaFile, Destination);
  CurrentFileArea.FileName := '';
  CurrentFileArea.CreateDate := ltime;
  Write(FileAreaFile, CurrentFileArea);
  Close(FileAreaFile);
  Inc(maxulb);
  FileAreasChanged := True;
end;

{ Access FILES.IDX. }
procedure dlbed(Index: Integer);
var
  I: Integer;
  Area: FAreaRec;  { Data read from FileAreaFile }
  IndexFile: file of FileIdxRec;  { File opened using Config.DataPath }
  Entry: FileIdxRec;  { Data read from IndexFile }
begin
  OpenFile(FileAreaFile, 18, SizeOf(FAreaRec));
  Seek(FileAreaFile, Index);
  Read(FileAreaFile, CurrentFileArea);
  Close(FileAreaFile);
  nl;
  sprint('`07Selected area: `0E' + CurrentFileArea.Desc);
  if pynq('`0CDelete this? [~&Y]: `0B', False) then
  begin
    syslog('* Deleted file area: `0E' + CurrentFileArea.Desc + '`07');
    for I := Index to maxulb - 2 do
    begin
      OpenFile(FileAreaFile, 18, SizeOf(FAreaRec));
      Seek(FileAreaFile, I + 1);
      Read(FileAreaFile, Area);
      Seek(FileAreaFile, I);
      Write(FileAreaFile, Area);
      Close(FileAreaFile);
    end;
    OpenFile(FileAreaFile, 18, SizeOf(FAreaRec));
    Seek(FileAreaFile, maxulb - 1);
    Truncate(FileAreaFile);
    Close(FileAreaFile);
    sprint('`07Updating file area index (FAREAS.IDX) . . . ');
    ShiftAreaIdx(Index, -1, False);
    sprint('`07Updating files index (FILES.IDX) . . . ');
    Assign(IndexFile, Config.DataPath + 'FILES.IDX');
    OpenFile(IndexFile, 66, SizeOf(FileIdxRec));
    Seek(IndexFile, 1);
    while not Eof(IndexFile) do
    begin
      Read(IndexFile, Entry);
      if Entry.FileBase >= Index then
      begin
        if Entry.FileBase = Index then Entry.FileBase := -1
        else Dec(Entry.FileBase);
        Seek(IndexFile, FilePos(IndexFile) - 1);
        Write(IndexFile, Entry);
      end;
    end;
    Close(IndexFile);
    Dec(maxulb);
    FileAreasChanged := True;
    DeleteAreaIdx(CurrentFileArea.FileName, False);
    if CurrentFileArea.FileName <> '' then
      if pynq('`0CDelete *.FB? directory files? [~&Y]: `0B', True) then
        killfbfiles;
  end;
end;

{ Access FILES.IDX. }
procedure dlbep(Source, Destination: Integer);
var
  SavedArea: FAreaRec;  { Data read from FileAreaFile }
  I, Step, Count: Integer;  { I, step and count for dlbep }
  IndexFile: file of FileIdxRec;  { File opened using Config.DataPath }
  Entry: FileIdxRec;  { Data read from IndexFile }
  Reserved: array[1..140] of Byte; { Original frame space. }
begin
  OpenFile(FileAreaFile, 18, SizeOf(FAreaRec));
  Seek(FileAreaFile, Source);
  Read(FileAreaFile, SavedArea);
  Count := FileSize(FileAreaFile);
  if Destination > Source then Dec(Destination);
  I := Source;
  if Source > Destination then Step := -1 else Step := 1;
  while I <> Destination do
  begin
    if I + Step < Count then
    begin
      Seek(FileAreaFile, I + Step);
      Read(FileAreaFile, CurrentFileArea);
      Seek(FileAreaFile, I);
      Write(FileAreaFile, CurrentFileArea);
    end;
    Inc(I, Step);
  end;
  sprint('`07Updating file area index (FAREAS.IDX) . . . ');
  MoveAreaIdx(Destination, Source, False);
  sprint('`07Updating files index (FILES.IDX) . . . ');
  Assign(IndexFile, Config.DataPath + 'FILES.IDX');
  OpenFile(IndexFile, 66, SizeOf(FileIdxRec));
  Seek(IndexFile, 1);
  while not Eof(IndexFile) do
  begin
    Read(IndexFile, Entry);
    if Entry.FileBase = Source then
    begin
      Entry.FileBase := Destination;
      Seek(IndexFile, FilePos(IndexFile) - 1);
      Write(IndexFile, Entry);
    end
    else if (Destination < Source) and (Entry.FileBase >= Destination) and (Entry.FileBase < Source) then
    begin
      Inc(Entry.FileBase);
      Seek(IndexFile, FilePos(IndexFile) - 1);
      Write(IndexFile, Entry);
    end
    else if (Destination > Source) and (Entry.FileBase > Source) and (Entry.FileBase <= Destination) then
    begin
      Dec(Entry.FileBase);
      Seek(IndexFile, FilePos(IndexFile) - 1);
      Write(IndexFile, Entry);
    end;
  end;
  Close(IndexFile);
  Seek(FileAreaFile, Destination);
  Write(FileAreaFile, SavedArea);
  Close(FileAreaFile);
  FileAreasChanged := True;
end;

{ Update Key and OldPath during dlbem. }
procedure dlbem(Index: Integer);
var
  Reserved: Integer; { Original frame slot. }
  Key, FlagKey: Char;  { Key and flag key for dlbem }
  Name: String[8];  { Name for dlbem }
  OldPath, NewPath: String;  { Old path and new path for dlbem }
  OK, NoSpace: Boolean;  { Ok and no space flag for dlbem }
begin
  Key := ' ';
  OpenFile(FileAreaFile, 16, SizeOf(FAreaRec));
  Seek(FileAreaFile, Index);
  Read(FileAreaFile, CurrentFileArea);
  Close(FileAreaFile);
  repeat
    if Key <> '?' then
    begin
      sysophead('File Area Manager - Editing #' + cstrl(Index) + ' of ' + cstrl(maxulb - 1));
      printopt('A. Description    ', '`0E' + CurrentFileArea.Desc);
      printopt('B. Filename       ', CurrentFileArea.FileName);
      printopt('C. *.FB? path     ', qstr(CurrentFileArea.FilePath));
      printopt('D. Files path     ', qstr(CurrentFileArea.Path));
      printopt('   Detected media ', '`09' + DiskTypeNames[disktype(CurrentFileArea.Path)]);
      printopt('E. CD-ROM media   ', aonoff(fbcdrom in CurrentFileArea.FStatus,
        syn(True) + ', ' + aonoff(CurrentFileArea.CDLabel = '',
          'Volume label not matched', 'Volume label ' + qstr(CurrentFileArea.CDLabel)),
        syn(False)));
      printopt('F. List header    ', CurrentFileArea.InfoFile);
      printopt('G. List ACS       ', qstr(CurrentFileArea.ListACS));
      printopt('H. Names ACS      ', qstr(CurrentFileArea.NameACS));
      printopt('I. Upload ACS     ', qstr(CurrentFileArea.ULACS));
      printopt('K. Download ACS   ', qstr(CurrentFileArea.DLACS));
      printopt('L. SysOp ACS      ', qstr(CurrentFileArea.SysOpACS));
      printopt('M. Archive type   ', aonoff(CurrentFileArea.ArcType = '', 'None', CurrentFileArea.ArcType));
      printopt('N. Flags          ', flagstate(CurrentFileArea));
      printopt('O. Scan type      ', aonoff(CurrentFileArea.ScanType = 0, 'Default ON',
        aonoff(CurrentFileArea.ScanType = 1, 'Default OFF', 'Mandatory')));
    end;
    nl;
    lprompt('`09Edit menu (?=help) : `0B');
    onek(Key, 'QABCDEFGHIKLMNO[]J?'#13);
    nl;
    case Key of
      '?': begin
             keyprompt(17, 11, #13'Redisplay', '#Modify Item');
             keyprompt(17, 11, '[Previous Area', ']Next Area');
             keyprompt(17, 11, 'Jump to Area', 'Quit');
           end;
      'A': input('`09Enter description: `0E', CurrentFileArea.Desc, 40, 0, 2);
      'B': begin
             OldPath := fbpath + CurrentFileArea.FileName;
             Name := CurrentFileArea.FileName;
             inputset('`09Enter new filename: `1F', Name, 8,
               ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
             if (Name <> '') and (Name <> CurrentFileArea.FileName) then
               if FindAreaIdx(Name, False, False) >= 0 then
                 pausemsg('`0CFile area already exists with same filename.')
               else
               begin
                 DeleteAreaIdx(CurrentFileArea.FileName, False);
                 AddAreaIdx(Name, False, Index);
                 NewPath := fbpath + Name;
                 if CurrentFileArea.FileName <> '' then
                   if exist(OldPath + '.*') and (not exist(NewPath + '.*')) then
                   begin
                     nl;
                     if pynq('`0CRename old files? [~&Y]: `0B', True) then
                     begin
                       movefile1(OldPath + '.FSI', NewPath + '.FSI');
                       movefile1(OldPath + '.FB', NewPath + '.FB');
                       movefile1(OldPath + '.FBE', NewPath + '.FBE');
                     end;
                   end;
                 CurrentFileArea.FileName := Name;
               end;
           end;
      'C': begin
             Name := CurrentFileArea.FilePath;
             OldPath := Config.FilePath;
             sprint('`07Default *.FB? data path: ' + qstr(OldPath));
             if pynq('`0CUse default *.FB? data path? [~&Y]: `0B', False) then
             begin
               CurrentFileArea.FilePath := OldPath;
               if not existdir(CurrentFileArea.FilePath) then
               begin
                 nl;
                 if pynq('`0CDirectory does not exist, create it now? [~&Y]: `0B', True) then
                   if not mkpath(CurrentFileArea.FilePath) then
                     pausemsg('`0CCould not create directory, please check for errors.');
               end;
             end
             else
             begin
               nl;
               inputpath('`09Enter *.FB? storage path: `1F', CurrentFileArea.FilePath, 40, True);
             end;
             if Name = '' then Name := Config.FilePath;
             if CurrentFileArea.FilePath = '' then CurrentFileArea.FilePath := Config.FilePath;
             if (CurrentFileArea.FileName <> '') and (Name <> CurrentFileArea.FilePath) then
             begin
               MoveFile(OK, NoSpace, True, Name + '.FSI', CurrentFileArea.FilePath + '.FSI');
               MoveFile(OK, NoSpace, True, Name + '.FB', CurrentFileArea.FilePath + '.FB');
               MoveFile(OK, NoSpace, True, Name + '.FBE', CurrentFileArea.FilePath + '.FBE');
             end;
           end;
      'D': begin
             OK := disktype(CurrentFileArea.Path) = 3;
             inputpath('`09Enter file storage path: `1F', CurrentFileArea.Path, 40, not OK);
             if OK and (not (fbcdrom in CurrentFileArea.FStatus)) then
               if pynq('~SM`0CPath is located on a CD-ROM, enable CD-ROM media support for area? [~&Y]: `0B',
                 True) then
                 Include(CurrentFileArea.FStatus, fbcdrom)
               else Exclude(CurrentFileArea.FStatus, fbcdrom);
           end;
      'E': if pynq('`0CEnable CD-ROM media support for area? [~&Y]: `0B',
                 True) then
           begin
             Include(CurrentFileArea.FStatus, fbcdrom);
             if pynq('`0CEnable CD-ROM volume label matching (no match=offline CD)? [~&Y]: `0B', True) then
             begin
               nl;
               sprint('`07Label of CD-ROM currently in drive ' + Chr(exdrv(CurrentFileArea.Path) + 64) +
                 ': is "' + drivelabel(CurrentFileArea.Path) + '"');
               input('`09Enter CD-ROM volume label: `1F', CurrentFileArea.CDLabel, 11, 1, 0);
             end
             else CurrentFileArea.CDLabel := '';
           end
           else Exclude(CurrentFileArea.FStatus, fbcdrom);
      'F': inputset('`09Enter header filename: `1F', CurrentFileArea.InfoFile, 8,
             ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
      'G': inputdefault('`07Enter file list (view) ACS:~SM`09:`1F', CurrentFileArea.ListACS);
      'H': inputdefault('`07Enter view uploader name ACS:~SM`09:`1F', CurrentFileArea.NameACS);
      'I': inputdefault('`07Enter upload ACS:~SM`09:`1F', CurrentFileArea.ULACS);
      'K': inputdefault('`07Enter download ACS:~SM`09:`1F', CurrentFileArea.DLACS);
      'L': inputdefault('`07Enter sysop ACS:~SM`09:`1F', CurrentFileArea.SysOpACS);
      'M': begin
             OldPath := listarctypes;
             if OldPath = '' then pausemsg('`0CNo archive formats available!')
             else
             begin
               sprint('`07Available archive formats: `0E' + OldPath);
               OldPath := CurrentFileArea.ArcType;
               if OldPath = '' then OldPath := 'None';
               sprint('`07Current area format: `0B' + OldPath);
               nl;
               Name := '';
               inputset('`09Enter archive type (blank=none): `1F', Name, 3,
                 ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
               if (Name = '') or (arctype(Name) <> 0) then CurrentFileArea.ArcType := Name
               else pausemsg('`0CArchive format is not supported!');
             end;
           end;
      'N': repeat
             lprompt('`09Toggle flags?  ?=Help <ENTER>=Quit  [' + flagstate(CurrentFileArea) + ']: `0B');
             onek(FlagKey, #13'?GNV');
             if FlagKey = '?' then
             begin
               nl;
               keyprompt(15, 11, 'Gif Specs', 'Visible to all');
               keyprompt(15, 11, 'No-Ratio', '');
               nl;
             end
             else if FlagKey <> #13 then
               case FlagKey of
                 'G': if fbusegifspecs in CurrentFileArea.FStatus then
                        CurrentFileArea.FStatus := CurrentFileArea.FStatus - [fbusegifspecs]
                      else CurrentFileArea.FStatus := CurrentFileArea.FStatus + [fbusegifspecs];
                 'N': if fbnoratio in CurrentFileArea.FStatus then
                        CurrentFileArea.FStatus := CurrentFileArea.FStatus - [fbnoratio]
                      else CurrentFileArea.FStatus := CurrentFileArea.FStatus + [fbnoratio];
                 'V': if fbvisible in CurrentFileArea.FStatus then
                        CurrentFileArea.FStatus := CurrentFileArea.FStatus - [fbvisible]
                      else CurrentFileArea.FStatus := CurrentFileArea.FStatus + [fbvisible];
               end;
           until (FlagKey = #13) or HangUp;
      'O': CurrentFileArea.ScanType := (CurrentFileArea.ScanType + 1) mod 3;
      '[': if Index > 0 then
           begin
             OpenFile(FileAreaFile, 66, SizeOf(FAreaRec));
             Seek(FileAreaFile, Index);
             Write(FileAreaFile, CurrentFileArea);
             Dec(Index);
             Seek(FileAreaFile, Index);
             Read(FileAreaFile, CurrentFileArea);
             Close(FileAreaFile);
           end
           else Key := ' ';
      ']': if maxulb - 1 > Index then
           begin
             OpenFile(FileAreaFile, 66, SizeOf(FAreaRec));
             Seek(FileAreaFile, Index);
             Write(FileAreaFile, CurrentFileArea);
             Inc(Index);
             Seek(FileAreaFile, Index);
             Read(FileAreaFile, CurrentFileArea);
             Close(FileAreaFile);
           end
           else Key := ' ';
      'J': begin
             OpenFile(FileAreaFile, 66, SizeOf(FAreaRec));
             Seek(FileAreaFile, Index);
             Write(FileAreaFile, CurrentFileArea);
             Close(FileAreaFile);
             if inuq('`09Jump to which entry (~&1-~&2): `1F', Index, 0, maxulb - 1) then
             begin
               OpenFile(FileAreaFile, 66, SizeOf(FAreaRec));
               Seek(FileAreaFile, Index);
               Read(FileAreaFile, CurrentFileArea);
               Close(FileAreaFile);
             end
             else Key := ' ';
           end;
      'Q': begin
             OpenFile(FileAreaFile, 66, SizeOf(FAreaRec));
             Seek(FileAreaFile, Index);
             Write(FileAreaFile, CurrentFileArea);
             Close(FileAreaFile);
           end;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Access TGFAREA.NOW. }
procedure dlboardedit;
var
  SavedPause, DisplayMode: Byte;  { Saved pause and display mode for dlboardedit }
  Key: Char;  { Key for dlboardedit }
  Reserved: Byte; { Original frame slot. }
  First, Found, Other, Index: Integer;  { First, found, other and index for dlboardedit }
  Name: String[10];  { Name for dlboardedit }
begin
  DisplayMode := 1;
  FileAreasChanged := False;
  Key := #0;
  SavedPause := pausemode;
  First := 0;
  repeat
    pausemode := 3;
    if Key <> '?' then
    begin
      sysophead('File Area Manager');
      case DisplayMode of
        1: begin
             sprint('`09Area# Description                 File Path                      Filename Flags');
             sprint('----- --------------------------- ------------------------------ -------- -----');
           end;
        2: begin
             sprint('`09Area# Description                 Data Path                      Creation Date');
             sprint('----- --------------------------- ------------------------------ -------------');
           end;
        3: begin
             sprint('`09Area# Description                 Upload ACS           Download ACS');
             sprint('----- --------------------------- -------------------- --------------------');
           end;
        4: begin
             sprint('`09Area# Description                 SysOp ACS            List/View ACS');
             sprint('----- --------------------------- -------------------- --------------------');
           end;
        5: begin
             sprint('`09Area# Description                 See Upload Name ACS  CD Label');
             sprint('----- --------------------------- -------------------- -------------------');
           end;
        6: begin
             sprint('`09Area# Description                 Arc Scan Header');
             sprint('----- --------------------------- --- ---- --------');
           end;
      end;
      Index := First;
      abort := False;
      while (Index < maxulb) and (not abort) and (not HangUp) do
      begin
        OpenFile(FileAreaFile, 16, SizeOf(FAreaRec));
        Seek(FileAreaFile, Index);
        Read(FileAreaFile, CurrentFileArea);
        Close(FileAreaFile);
        case DisplayMode of
          1: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentFileArea.Desc, 27) +
               ' `0B' + mln(CurrentFileArea.Path, 30) +
               ' ' + mln(CurrentFileArea.FileName, 8) +
               ' `0A' + flagstate(CurrentFileArea));
          2: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentFileArea.Desc, 27) +
               ' `0B' + mln(CurrentFileArea.FilePath, 30) +
               '   `0A' + unix2ufmt(CurrentFileArea.CreateDate));
          3: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentFileArea.Desc, 27) +
               ' `0B' + mln(CurrentFileArea.ULACS, 20) +
               ' ' + mln(CurrentFileArea.DLACS, 20));
          4: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentFileArea.Desc, 27) +
               ' `0B' + mln(CurrentFileArea.SysOpACS, 20) +
               ' ' + mln(CurrentFileArea.ListACS, 20));
          5: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentFileArea.Desc, 27) +
               ' `0B' + mln(CurrentFileArea.NameACS, 20) +
               ' ' + aonoff(fbcdrom in CurrentFileArea.FStatus, CurrentFileArea.CDLabel, '`0EN/A'));
          6: print('`0B' + mln(cstrl(Index), 5) +
               ' `0E' + mln(CurrentFileArea.Desc, 27) +
               ' `0A' + mln(aonoff(CurrentFileArea.ArcType = '', '---', CurrentFileArea.ArcType), 3) +
               ' `0B' + mln(aonoff(CurrentFileArea.ScanType = 0, 'On',
                 aonoff(CurrentFileArea.ScanType = 1, 'Off', 'Mand')), 4) +
               ' ' + mln(CurrentFileArea.InfoFile, 8));
        end;
        Inc(Index);
        if ThisUser.PageLen - 3 <= lil then Break;
      end;
    end;
    pausemode := SavedPause;
    nl;
    lprompt('`09File area manager ([,]=Prev/Next,?=Help) : `0B');
    onek(Key, 'QCDIMPST[]?'#13);
    if Key <> 'S' then nl;
    case Key of
      '?': begin
             keyprompt(18, 11, #13'Redisplay', 'Quit');
             keyprompt(18, 11, '[Prev page', ']Next page');
             keyprompt(18, 11, 'Copy area', 'Position area');
             keyprompt(18, 11, 'Delete area', 'Search for area');
             keyprompt(18, 11, 'Insert area', 'Toggle Display');
             keyprompt(18, 11, 'Modify area', '');
           end;
      '[': begin
             First := First - ThisUser.PageLen + 8;
             if First < 0 then First := 0;
           end;
      ']': if ThisUser.PageLen + First - 8 < maxulb then
             First := ThisUser.PageLen + First - 8;
      'Q': begin
             OpenFile(FileAreaFile, 16, SizeOf(FAreaRec));
             while (not Eof(FileAreaFile)) and (Key = 'Q') do
             begin
               Read(FileAreaFile, CurrentFileArea);
               if CurrentFileArea.FileName = '' then
               begin
                 pausemsg('`0CFilename for ' + CurrentFileArea.Desc + '`0C is blank!');
                 Key := '!';
               end;
             end;
             Close(FileAreaFile);
           end;
      'C': if inuq('`09Copy which area (~&1-~&2): `1F', Index, 0, maxulb - 1) then
             if inuq('`09Insert before which area (~&1-~&2): `1F', Other, 0, maxulb) then
               fbase_ins(Index, Other);
      'D': if maxulb > 0 then
             if inuq('`09Delete which area (~&1-~&2): `1F', Index, 0, maxulb - 1) then
               dlbed(Index);
      'I': if inuq('`09Insert before which area (~&1-~&2): `1F', Index, 0, maxulb) then
             if inuq('`09Insert how many areas (1-~&2)? [1]: `1F', Other, 0, 999) then
               dlbei(Index, Other)
             else dlbei(Index, 1);
      'M': if inuq('`09Modify which area (~&1-~&2): `1F', Index, 0, maxulb - 1) then
             dlbem(Index);
      'P': if inuq('`09Move which area (~&1-~&2): `1F', Index, 0, maxulb - 1) then
             if inuq('`09Move before which area (~&1-~&2): `1F', Other, 0, maxulb) then
               if (Other <> Index) and (Index + 1 <> Other) then
                 dlbep(Index, Other);
      'S': begin
             Name := '';
             inputset('`09Enter filename of file area for search: `1F', Name, 8,
               ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
             if Name <> '' then
             begin
               Found := FindAreaIdx(Name, False, False);
               if Found >= 0 then dlbem(Found)
               else pausemsg('`0CFile area with filename "' + Name + '" not found.');
             end;
           end;
      'T': DisplayMode := DisplayMode mod 6 + 1;
    end;
  until (Key = 'Q') or HangUp;
  if FileAreasChanged then makesem('TGFAREA.NOW');
  newcomptables;
  readuboard := -1;
  loadfileboard(CurrentFileAreaNum);
end;

end.
