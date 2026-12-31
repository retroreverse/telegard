unit FILEUTIL;

{ External interfaces verified at the DOSFILE call sites. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

var
  CurrentFileScan: FBScanRec;  { Working FBScanRec record }

function align(S: String): String;
procedure gfn(var Filter: String; Prompt: String);
function fit(Name, Mask: astr): Boolean;
function bslash(TrailingSlash: Boolean; Path: String): String;
function filepoints(Size: LongInt; Rate: Word): Word;
function stripext(S: astr): astr;
procedure getgifspecs(Name: astr; var Width, Height, Colors: Word; var Kind: astr);

function isgifext(Name: String): Boolean;

function istextext(Name: String): Boolean;
procedure addgifdesc(Spec: String; var Entry: FBRec; var Desc: FileDescription);
procedure fileinfo(var Entry: FBRec; var Description: FileDescription; Editing: Boolean);
procedure getdiz(Path: String; var Entry: FBRec; var Description: FileDescription;
  Flag: Boolean; var Changed: Boolean);
procedure checktestinfo(var Entry: FBRec; var Description: FileDescription; var Passed: Boolean);
function fbpath: String;
procedure loadfdesc(var Entry: FBRec; var Description: FileDescription);
procedure savefdesc(var Entry: FBRec; var Desc: FileDescription);

procedure initdesc(var Entry: FBRec; var Description: FileDescription);
procedure countfiles;
procedure fiscan(Area: Integer);
procedure deleteff(Area: Integer);
procedure savefscan;

function IsGifSpecLine(S: String): Boolean;

procedure ReadJpegInfo(Name: astr; var Width, Height, Colors: Word; var Kind: astr);

procedure ReadBmpInfo(Name: astr; var Width, Height, Colors: Word; var Kind: astr);

procedure ReadGifInfo(Name: astr; var Width, Height, Colors: Word; var Kind: astr);

procedure NormalizeDescription(var Info: TestInfoRec; JoinLines: Boolean);

function FitsDescriptionLines(Info: TestInfoRec): Boolean;

function NextDescriptionLine(var Info: TestInfoRec; KeepLines: Boolean; var Index: Integer): String;

procedure ImportDescription(Info: TestInfoRec; var Entry: FBRec; var Desc: FileDescription);

procedure ReadDiz(Path: String; var Entry: FBRec; var Desc: FileDescription);

procedure LoadFileScan;

implementation

uses
  SQUISH, Common3, Logon2, ArcView, Dos, TimeJunk;

{ Remove the filename extension. }
function stripext(S: astr): astr;
begin
  while Pos('\', S) > 0 do Delete(S, 1, Pos('\', S));
  if Pos('.', S) > 0 then Delete(S, Pos('.', S), 255);
  stripext := S;
end;

{ Update Line and Entry.Description during fileinfo. }
procedure fileinfo(var Entry: FBRec; var Description: FileDescription; Editing: Boolean);
var
  I: Integer;
  Line: String;  { Line for fileinfo }
begin
  for I := 1 to 5 do Description[I].FileName := '';
  clearparams;
  setparam(1, sqoutsp(Entry.FileName));
  if not Editing then lprintn($2A5);
  lprintn(679);
  I := 0;
  repeat
    if I = 0 then Line := Entry.Description
    else Line := Description[(I - 1) div 5 + 1].Lines[(I - 1) mod 5 + 1];
    input(LangStr(678), Line, 45, 0, 0);
    if I = 0 then Entry.Description := Line
    else
    begin
      Description[(I - 1) div 5 + 1].Lines[(I - 1) mod 5 + 1] := Line;
      if Line <> '' then Description[(I - 1) div 5 + 1].FileName := Entry.FileName;
    end;
    if (Line = '') and (I = 0) then
    begin
      lprintn(680);
      Line := ' ';
    end
    else Inc(I);
  until HangUp or ((Line = '') or (I > 25));
  nl;
end;

{ Update Written and Info.Desc_Length during NormalizeDescription. }
procedure NormalizeDescription(var Info: TestInfoRec; JoinLines: Boolean);
var
  I, Written: Integer;  { I and written for NormalizeDescription }
begin
  Written := 0;
  for I := 1 to Info.Desc_Length do
  begin
    case Info.Desc[I] of
      #26: Break;
      else
      begin
        if Info.Desc[I] = #10 then
          if (Info.Desc[I - 1] = #13) or (Info.Desc[I + 1] = #13) then Continue
          else Info.Desc[I] := #13;
        Inc(Written);
        if JoinLines and (Info.Desc[I] = #13) then
        begin
          if Info.Desc[Written - 1] = ' ' then Dec(Written)
          else Info.Desc[Written] := ' ';
          Continue;
        end;
        Info.Desc[Written] := Info.Desc[I];
      end;
    end;
  end;
  Info.Desc_Length := Written;
end;

{ Update Columns during FitsDescriptionLines. }
function FitsDescriptionLines(Info: TestInfoRec): Boolean;
var
  I, J, Columns: Integer;  { I, j and columns for FitsDescriptionLines }
begin
  Columns := 0;
  for I := 1 to Info.Desc_Length do
    if Info.Desc[I] = #13 then
    begin
      for J := I - 1 downto 1 do
        if Info.Desc[J] = ' ' then Dec(Columns)
        else Break;
      if Columns > 45 then
      begin
        FitsDescriptionLines := False;
        Exit;
      end;
      Columns := 0;
    end
    else Inc(Columns);
  FitsDescriptionLines := (Columns <= 45) and True;
end;

{ Extract the next line of the file description. }
function NextDescriptionLine(var Info: TestInfoRec; KeepLines: Boolean; var Index: Integer): String;
var
  Line: String;  { Line for NextDescriptionLine }
  Split: Byte;  { Index into Line }
begin
  Line := '';
  repeat
    if Info.Desc[Index] <> #13 then Line := Line + Info.Desc[Index]
    else
    begin
      Inc(Index);
      if KeepLines then Break
      else if Index <= Info.Desc_Length then
        if Info.Desc[Index] <> ' ' then
        begin
          Line := Line + ' ';
          Dec(Index);
        end;
    end;
    Inc(Index);
    if not KeepLines then
      if Length(Line) > 45 then
      begin
        for Split := 46 downto 1 do
          if Line[Split] = ' ' then Break;
        if Split < 30 then Split := 46;
        Dec(Index, Length(Line) - Split + 1);
        Delete(Line, Split, Length(Line));
        while (Index < Info.Desc_Length) and (Info.Desc[Index] = ' ') do Inc(Index);
        Break;
      end;
  until Index > Info.Desc_Length;
  NextDescriptionLine := Line;
end;

{ Import description and update KeepLines. }
procedure ImportDescription(Info: TestInfoRec; var Entry: FBRec; var Desc: FileDescription);
var
  I, J: Integer;
  Line: String;  { Line from NextDescriptionLine }
  Index: Integer;  { Index for ImportDescription }
  KeepLines: Boolean;  { Keep lines from FitsDescriptionLines }
begin
  if (Info.Desc_FileName = '') and (Info.Exit_Level = 0) then Exit;
  for I := 1 to 5 do
  begin
    Desc[I].FileName := '';
    for J := 1 to 5 do Desc[I].Lines[J] := '';
  end;
  NormalizeDescription(Info, False);
  KeepLines := FitsDescriptionLines(Info);
  if Config.TruncDesc then KeepLines := True;
  if not KeepLines then NormalizeDescription(Info, True);
  Index := 1;
  I := 0;
  while (Index <= Info.Desc_Length) and (I < 25) do
  begin
    Line := NextDescriptionLine(Info, KeepLines, Index);
    if Line = '' then Line := ' ';
    if I = 0 then Entry.Description := Line
    else
    begin
      Desc[(I - 1) div 5 + 1].Lines[(I - 1) mod 5 + 1] := Line;
      if Line <> '' then Desc[(I - 1) div 5 + 1].FileName := Entry.FileName;
    end;
    Inc(I);
  end;
  for I := 25 downto 1 do
    if trim(Desc[(I - 1) div 5 + 1].Lines[(I - 1) mod 5 + 1]) = '' then
    begin
      Desc[(I - 1) div 5 + 1].Lines[(I - 1) mod 5 + 1] := '';
      if (I - 1) mod 5 = 0 then Desc[(I - 1) div 5 + 1].FileName := '';
    end
    else Break;
end;

{$I+}
{ Read diz using FILE_ID.DIZ. }
procedure ReadDiz(Path: String; var Entry: FBRec; var Desc: FileDescription);
var
  Info: TestInfoRec;  { Working TestInfoRec record }
  Input: File;  { File opened using Path }
begin
  Assign(Input, Path);
  OpenFile(Input, 64, 1);
  BlockRead(Input, Info.Desc, SizeOf(Info.Desc), Info.Desc_Length);
  Close(Input);
  Info.Desc_FileName := 'FILE_ID.DIZ';
  ImportDescription(Info, Entry, Desc);
end;
{$I-}


{$I+}
{ Load file scan and update CurrentFileScan.FileScan. }
procedure LoadFileScan;
begin
  OpenFile(FileScanFile, 66, SizeOf(FBScanRec));
  while ThisUser.userID - 1 >= FileSize(FileScanFile) do
  begin
    case CurrentFileArea.ScanType of
      0, 2: CurrentFileScan.FileScan := True;
      1: CurrentFileScan.FileScan := False;
    end;
    Write(FileScanFile, CurrentFileScan);
  end;
  Seek(FileScanFile, ThisUser.userID - 1);
  Read(FileScanFile, CurrentFileScan);
  Close(FileScanFile);
end;

{ Save fscan using OpenFile. }
procedure savefscan;
begin
  OpenFile(FileScanFile, 65, SizeOf(FBScanRec));
  Seek(FileScanFile, ThisUser.userID - 1);
  Write(FileScanFile, CurrentFileScan);
  Close(FileScanFile);
end;

{ Count files and update FileAreaCount. }
procedure countfiles;
var
  Entry: FBRec;  { Data read from FileBase }
begin
  FileAreaCount := 0;
  FileAreaBytes := 0;
  OpenFile(FileBase, 64, SizeOf(FBRec));
  while not Eof(FileBase) do
  begin
    Read(FileBase, Entry);
    Inc(FileAreaCount);
    Inc(FileAreaBytes, Entry.Size);
  end;
  Close(FileBase);
end;

{$I-}
{ Evaluate fbpath using CurrentFileArea and filepath. }
function fbpath: String;
begin
  if CurrentFileArea.filepath = '' then fbpath := Config.FilePath
  else fbpath := CurrentFileArea.filepath;
end;

{$I+}
{ Update readuboard during fiscan. }
procedure fiscan(Area: Integer);
begin
  if CurrentFileAreaNum <> Area then loadfileboard(Area);
  if readuboard <> Area then
  begin
    Assign(FileBase, fbpath + CurrentFileArea.FileName + '.FB');
    {$I-} OpenFile(FileBase, 64, SizeOf(FBRec)); {$I+}
    if IOResult = 2 then Rewrite(FileBase);
    Close(FileBase);
    Assign(FileExtFile, fbpath + CurrentFileArea.FileName + '.FBE');
    {$I-} OpenFile(FileExtFile, 64, SizeOf(FileExtData)); {$I+}
    if IOResult = 2 then Rewrite(FileExtFile);
    Close(FileExtFile);
    Assign(FileScanFile, fbpath + CurrentFileArea.FileName + '.FSI');
    {$I-} OpenFile(FileScanFile, 64, SizeOf(FBScanRec)); {$I+}
    if IOResult = 2 then Rewrite(FileScanFile);
    Close(FileScanFile);
    LoadFileScan;
    readuboard := Area;
  end;
end;


{$I+}
{ Load fdesc and update Link. }
procedure loadfdesc(var Entry: FBRec; var Description: FileDescription);
var
  DiskEntry: FileExtData;  { Data read from FileExtFile }
  I: Integer;
  Link: LongInt;  { Record position for FileExtFile }
begin
  for I := 1 to 5 do
  begin
    FillChar(Description[I].Disk, SizeOf(FileExtData), 0);
    Description[I].NextLink := -1;
    Description[I].Disk.NextLink := -1;
  end;
  if Entry.Extended > -1 then
  begin
    OpenFile(FileExtFile, 64, SizeOf(DiskEntry));
    if FileSize(FileExtFile) > Entry.Extended then
    begin
      Link := Entry.Extended;
      I := 0;
      repeat
        Inc(I);
        Seek(FileExtFile, Link);
        Read(FileExtFile, DiskEntry);
        if DiskEntry.FileName = Entry.FileName then
        begin
          Description[I].Disk := DiskEntry;
          Description[I].NextLink := Link;
        end;
        Link := DiskEntry.NextLink;
        if FileSize(FileExtFile) <= Link then Link := -1;
      until (DiskEntry.FileName <> Entry.FileName) or ((Link = -1) or (I = 5));
    end;
    Close(FileExtFile);
  end;
end;

{ Save fdesc and update Link. }
procedure savefdesc(var Entry: FBRec; var Desc: FileDescription);
var
  DiskEntry: FileExtData;  { Data read from FileExtFile }
  I: Integer;
  Link: LongInt;  { Record position for FileExtFile }
begin
  OpenFile(FileExtFile, 66, SizeOf(DiskEntry));
  for I := 1 to 5 do
  begin
    Link := -1;
    if Desc[I].FileName = '' then
    begin
      FillChar(Desc[I].Disk, SizeOf(FileExtData), 0);
      if Desc[I].NextLink <> -1 then Link := Desc[I].NextLink;
      Desc[I].Disk.NextLink := -1;
      Desc[I].NextLink := -1;
    end
    else
    begin
      if Desc[I].NextLink <> -1 then Link := Desc[I].NextLink
      else
      begin
        Seek(FileExtFile, 0);
        while (not Eof(FileExtFile)) and (Link = -1) do
        begin
          Read(FileExtFile, DiskEntry);
          if DiskEntry.FileName = '' then Link := FilePos(FileExtFile) - 1;
        end;
        if Link = -1 then Link := FileSize(FileExtFile);
        Desc[I].NextLink := Link;
      end;
    end;
    if (FileSize(FileExtFile) >= Link) and (Link <> -1) then
    begin
      Seek(FileExtFile, Link);
      Write(FileExtFile, Desc[I].Disk);
    end;
  end;
  for I := 1 to 5 do
  begin
    if I < 5 then Desc[I].Disk.NextLink := Desc[I + 1].NextLink
    else Desc[I].Disk.NextLink := -1;
    if Desc[I].FileName <> '' then
    begin
      Seek(FileExtFile, Desc[I].NextLink);
      Write(FileExtFile, Desc[I].Disk);
    end;
  end;
  Entry.Extended := Desc[1].NextLink;
  Close(FileExtFile);
end;


{ Call OpenFile and loadfdesc from deleteff. }
procedure deleteff(Area: Integer);
var
  Count, I: Integer;  { Count and i for deleteff }
  Entry: FBRec;  { Data read from FileBase }
  Desc: FileDescription;  { Description for deleteff }
begin
  OpenFile(FileBase, 66, SizeOf(FBRec));
  Count := FileSize(FileBase);
  if (Count > 0) and (Area < Count) then
  begin
    Seek(FileBase, Area);
    Read(FileBase, Entry);
    loadfdesc(Entry, Desc);
    for I := 1 to 5 do Desc[I].FileName := '';
    savefdesc(Entry, Desc);
    DeleteFileIdx(Entry.FileName);
    for I := Area to Count - 2 do
    begin
      Seek(FileBase, I + 1);
      Read(FileBase, Entry);
      Seek(FileBase, I);
      Write(FileBase, Entry);
    end;
    Seek(FileBase, Count - 1);
    Truncate(FileBase);
  end;
  Close(FileBase);
end;
{$I-}


{ Update Dot and Base during align. }
function align(S: String): String;
var
  Base: String[8];  { Base for align }
  Extension: String[3];  { File name suffix }
  Dot: Integer;  { Dot for align }

  { Expand mask and update Part. }
  procedure ExpandMask(var Part: String; Width: Integer);
  var
    I: Integer;
  begin
    Part := mln(Part, Width);
    I := Pos('*', Part);
    if I > 0 then
      while I <= Width do
      begin
        Part[I] := '?';
        Inc(I);
      end;
    I := Pos(' ', Part);
    if I > 0 then
      while I <= Width do
      begin
        Part[I] := ' ';
        Inc(I);
      end;
  end;

begin
  Dot := Pos('.', S);
  if Dot = 0 then
  begin
    Base := S;
    Extension := '';
  end
  else
  begin
    Base := Copy(S, 1, Dot - 1);
    Extension := Copy(S, Dot + 1, 3);
  end;
  ExpandMask(Base, 8);
  ExpandMask(Extension, 3);
  align := Base + '.' + Extension;
end;

{ Update Filter and NodelistInputHelp during gfn. }
procedure gfn(var Filter: String; Prompt: String);
begin
  if Prompt <> '' then lprint(Prompt);
  nl;
  lprintn(500);
  Filter := '';
  NodelistInputHelp := '*.*';
  inputset(LangStr(501), Filter, 12,
    ['!', '#'..'&', '('..'*', '-'..'.', '0'..'9', '?'..'Z', '^'..'_', '{', '}'..'~']);
  if Pos('.', Filter) = 0 then Filter := Filter + '*.*';
  Filter := align(Filter);
end;

{ Return Path. }
function bslash(TrailingSlash: Boolean; Path: String): String;
begin
  while Path[Length(Path)] = '\' do Path := Copy(Path, 1, Length(Path) - 1);
  if TrailingSlash then Path := Path + '\';
  bslash := Path;
end;

{ Return Matches. }
function fit(Name, Mask: astr): Boolean;
var
  I: Integer;
  Matches: Boolean;  { Matches flag for fit }
begin
  Matches := True;
  I := 1;
  while Matches and (I <= 12) do
  begin
    if Mask[I] <> '?' then
      if Mask[I] <> Name[I] then Matches := False;
    Inc(I);
  end;
  fit := Matches;
end;

{ Check IsGifSpecLine for the caller. }
function IsGifSpecLine(S: String): Boolean;
begin
  IsGifSpecLine := (Copy(S, 1, 9) = '(GifSpec=') and (Pos('x', S) <> 0) and
    (Pos('c,', S) <> 0) and (Pos(')', S) <> 0);
end;

{ Update Name during istextext. }
function istextext(Name: String): Boolean;
begin
  Name := align(stripname(sqoutsp(Name)));
  Name := allcaps(Copy(Name, Length(Name) - 2, 3));
  istextext := (Name = 'TXT') or (Name = 'AVT') or (Name = 'ANS') or
    (Name = 'RIP') or (Name = 'MSG');
end;

{ Update Name during isgifext. }
function isgifext(Name: String): Boolean;
begin
  Name := align(stripname(sqoutsp(Name)));
  Name := allcaps(Copy(Name, Length(Name) - 2, 3));
  isgifext := (Name = 'GIF') or (Name = 'BMP') or (Name = 'JPG');
end;

{$I+}

{ Read jpeg info and update Width. }
procedure ReadJpegInfo(Name: astr; var Width, Height, Colors: Word; var Kind: astr);
var
  SegmentLength, Marker: Word;  { Segment length and marker for ReadJpegInfo }
  Sample: Byte;  { Data read from ImageFile }
  Header: String[20];  { Data read from ImageFile }
  ImageFile: File;  { File opened using Name }

  { Call BlockRead for ReadJpegInfo. }
  procedure SkipBytes(Count: LongInt);
  begin
    while (Count > 0) and (not Eof(ImageFile)) do
    begin
      BlockRead(ImageFile, Sample, 1);
      Dec(Count);
    end;
  end;

begin
  Width := 0;
  Height := 0;
  Colors := 0;
  Kind := 'NOTGIF';
  Assign(ImageFile, Name);
  {$I-} OpenFile(ImageFile, 64, 1); {$I+}
  if IOResult > 0 then Exit;
  if FileSize(ImageFile) >= 35 then
  begin
    BlockRead(ImageFile, Marker, 2);
    if Marker <> $D8FF then Exit;
    BlockRead(ImageFile, Marker, 2);
    BlockRead(ImageFile, SegmentLength, 2);
    if Swap(SegmentLength) - 2 < 5 then Exit;
    BlockRead(ImageFile, Header[1], 5);
    Header[0] := #5;
    if Header <> 'JFIF'#0 then Exit;
    SkipBytes(Swap(SegmentLength) - 7);
    while (Marker <> $DAFF) and ((not Eof(ImageFile)) and (Kind = 'NOTGIF')) do
    begin
      BlockRead(ImageFile, Marker, 2);
      case Marker of
        $E1FF..$EFFF, $D7FF, $C4FF, $DBFF, $FEFF:
          begin
            BlockRead(ImageFile, SegmentLength, 2);
            SkipBytes(Swap(SegmentLength) - 2);
          end;
        $C0FF:
          begin
            BlockRead(ImageFile, SegmentLength, 2);
            BlockRead(ImageFile, Sample, 1);
            BlockRead(ImageFile, Marker, 2);
            Height := Swap(Marker);
            BlockRead(ImageFile, Marker, 2);
            Width := Swap(Marker);
            BlockRead(ImageFile, Sample, 1);
            if Sample = 1 then Colors := 2
            else if Sample = 3 then Colors := 256
            else Colors := Sample;
            Kind := 'JFIF';
          end;
      end;
    end;
  end;
  Close(ImageFile);
end;

{ Read bmp info and update Width. }
procedure ReadBmpInfo(Name: astr; var Width, Height, Colors: Word; var Kind: astr);
var
  Reserved: Word;  { Reserved storage }
  Value: LongInt;  { Data read from ImageFile }
  Header: String[21];  { Data read from ImageFile }
  ImageFile: File;  { File opened using Name }
begin
  Width := 0;
  Height := 0;
  Colors := 0;
  Kind := 'NOTGIF';
  Assign(ImageFile, Name);
  {$I-} OpenFile(ImageFile, 64, 1); {$I+}
  if IOResult > 0 then Exit;
  if FileSize(ImageFile) >= 54 then
  begin
    Seek(ImageFile, 0);
    BlockRead(ImageFile, Header[1], 2);
    Header[0] := #2;
    if Header = 'BM' then
    begin
      Kind := 'BMP';
      BlockRead(ImageFile, Header, 16);
      BlockRead(ImageFile, Value, 4);
      Width := Value;
      BlockRead(ImageFile, Value, 4);
      Height := Value;
      BlockRead(ImageFile, Header, 20);
      BlockRead(ImageFile, Value, 4);
      Colors := Value;
    end;
  end;
  Close(ImageFile);
end;

{ Read gif info and update Width. }
procedure ReadGifInfo(Name: astr; var Width, Height, Colors: Word; var Kind: astr);
var
  Reserved: Word;  { Reserved storage }
  Flags: Byte;  { Data read from ImageFile }
  ImageFile: File;  { File opened using Name }
begin
  Width := 0;
  Height := 0;
  Colors := 0;
  Kind := 'NOTGIF';
  Assign(ImageFile, Name);
  {$I-} OpenFile(ImageFile, 64, 1); {$I+}
  if IOResult > 0 then Exit;
  if FileSize(ImageFile) >= 6 then
  begin
    Seek(ImageFile, 0);
    BlockRead(ImageFile, Kind[1], 6);
    Kind[0] := #6;
    if Copy(Kind, 1, 3) <> 'GIF' then Exit;
    BlockRead(ImageFile, Width, 2);
    BlockRead(ImageFile, Height, 2);
    BlockRead(ImageFile, Flags, 1);
    Colors := 1 shl ((Flags and 7) + 1);
  end;
  Close(ImageFile);
end;

{$I-}
{ Retrieve gifspecs and update Extension. }
procedure getgifspecs(Name: astr; var Width, Height, Colors: Word; var Kind: astr);
var
  Extension: String;  { Extension from align }
begin
  Extension := align(stripname(sqoutsp(Name)));
  Extension := allcaps(Copy(Extension, Length(Extension) - 2, 3));
  if Extension = 'GIF' then ReadGifInfo(Name, Width, Height, Colors, Kind)
  else if Extension = 'BMP' then ReadBmpInfo(Name, Width, Height, Colors, Kind)
  else if Extension = 'JPG' then ReadJpegInfo(Name, Width, Height, Colors, Kind);
end;

{ Add gifdesc and update Spec. }
procedure addgifdesc(Spec: String; var Entry: FBRec; var Desc: FileDescription);
var
  I, Reserved: Integer;  { I and reserved for addgifdesc }
  Line: String;  { Line for addgifdesc }
begin
  for I := 1 to 5 do Desc[I].FileName := '';
  if Config.GifSpecType = 1 then
  begin
    Spec := '(' + Spec + ') ';
    Line := Entry.Description;
    if IsGifSpecLine(Line) then
    begin
      Delete(Line, 1, Pos(',c', Line));
      Delete(Line, 1, Pos(')', Line));
    end;
    Entry.Description := Copy(Spec + Line, 1, 45);
  end
  else
  begin
    Spec := '(GifSpec=' + Spec + ')';
    I := 0;
    repeat
      if I = 0 then Line := Entry.Description
      else Line := Desc[(I - 1) div 5 + 1].Lines[(I - 1) mod 5 + 1];
      if IsGifSpecLine(Line) and (Spec <> '') then
      begin
        Delete(Line, 1, Pos(',c', Line));
        Delete(Line, 1, Pos(')', Line));
        if (Line <> '') and (Line[1] <> ' ') then Line := ' ' + Line;
        Line := Spec + Line;
        Spec := '';
      end;
      if (Line = '') and (Spec <> '') then
      begin
        Line := Spec;
        Spec := '';
      end;
      if I = 0 then Entry.Description := Line
      else
      begin
        Desc[(I - 1) div 5 + 1].Lines[(I - 1) mod 5 + 1] := Line;
        if Line <> '' then Desc[(I - 1) div 5 + 1].FileName := Entry.FileName;
      end;
      Inc(I);
    until (Line = '') or (I > 25);
  end;
end;

{ Check testinfo using TESTINFO.DAT. }
procedure checktestinfo(var Entry: FBRec; var Description: FileDescription; var Passed: Boolean);
var
  InfoFile: file of TestInfoRec;  { File opened using Config.TestPath }
  Info: TestInfoRec;  { Data read from InfoFile }
  Index: Integer;  { Record position for InfoFile }
  DosStamp: Dos.DateTime;  { DOS stamp for checktestinfo }
  Stamp: DateTimeRec;  { Working DateTimeRec record }
begin
  if Config.UseTestInfo then
  begin
    Assign(InfoFile, Config.TestPath + 'TESTINFO.DAT');
    OpenFile(InfoFile, 66, SizeOf(Info));
    {$I+}
    if IOResult <= 0 then
    begin
      Index := 0;
      while not Eof(InfoFile) do
      begin
        Seek(InfoFile, Index);
        Read(InfoFile, Info);
        if (not Info.BBSProcessed) and (Info.BBS_Type = 6) then
          if align(Info.File_Original.Name + '.' + Info.File_Original.Ext) = Entry.FileName then
          begin
            Entry.FileName := align(Info.File_Finished.Name + '.' + Info.File_Finished.Ext);
            Entry.Size := Info.File_Finished.Size;
            UnpackTime(Info.File_Finished.Date, DosStamp);
            Move(DosStamp, Stamp, SizeOf(DosStamp));
            Entry.FileDate := dt2unix(Stamp);
            if not Config.ImportFileID then Info.Desc_FileName := '';
            ImportDescription(Info, Entry, Description);
            if Passed then Passed := Info.Exit_Level = Config.PassedErrLvl;
            Info.Processed := True;
            Info.BBSProcessed := True;
            Seek(InfoFile, Index);
            Write(InfoFile, Info);
          end;
        Inc(Index);
      end;
      Close(InfoFile);
    end;
    {$I-}
  end;
end;


{ Retrieve diz using DESC.SDI and FILE_ID.DIZ. }
procedure getdiz(Path: String; var Entry: FBRec; var Description: FileDescription;
  Flag: Boolean; var Changed: Boolean);
var
  FileName: String;  { File name from sqoutsp }
begin
  FileName := sqoutsp(Path + Entry.FileName);
  Changed := False;
  if not Flag then Byte(Flag) := arctype(Copy(Entry.FileName, 10, 3));
  if (not Flag) or (Common.Archive.Decompress = '') then lprintn($311)
  else
  begin
    arcdecomp(Changed, Byte(Flag), FileName, ConfigDir + '\ARC', 'FILE_ID.DIZ DESC.SDI', False);
    Changed := True;
    if exist(ConfigDir + '\ARC\FILE_ID.DIZ') then
      ReadDiz(ConfigDir + '\ARC\FILE_ID.DIZ', Entry, Description)
    else if exist(ConfigDir + '\ARC\DESC.SDI') then
      ReadDiz(ConfigDir + '\ARC\DESC.SDI', Entry, Description)
    else Changed := False;
    if Changed then lprintn(692)
    else lprintn(693);
    kill(ConfigDir + '\ARC\FILE_ID.DIZ');
    kill(ConfigDir + '\ARC\DESC.SDI');
  end;
end;

{ Return Points. }
function filepoints(Size: LongInt; Rate: Word): Word;
var
  Points: LongInt;  { Points for filepoints }
begin
  if (Config.DLCheckType = 2) and (Config.ULFPKByte > 0) then
  begin
    Points := Size div 1024 div Config.ULFPKByte;
    Points := Rate * Points;
    if Points < 1 then Points := 1;
  end
  else Points := 0;
  if Points > 65535 then Points := 65535;
  filepoints := Points;
end;

{ Initialize description. }
procedure initdesc(var Entry: FBRec; var Description: FileDescription);
var
  Index: Integer;  { Index into Description }
begin
  for Index := 1 to 5 do Description[Index].FileName := Entry.FileName;
  for Index := 25 downto 1 do
    if Description[(Index - 1) div 5 + 1].Lines[(Index - 1) mod 5 + 1] = '' then
      if (Index - 1) mod 5 = 0 then Description[(Index - 1) div 5 + 1].FileName := '';
end;

end.
