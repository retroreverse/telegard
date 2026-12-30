unit ArcView;

{ Archive record access used by the archive manager. }
{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

function arctype(Extension: astr): Byte;
procedure viewarc(FileName: String);
function listarctypes: String;

procedure arcdecomp(var Passed: Boolean; Index: Integer; FileName, Pattern, Destination: astr; ReportError: Boolean);
procedure arccomp(var Passed: Boolean; Index: Integer; FileName, Pattern: astr);

procedure arccomment(var Passed: Boolean; Index: Word; FileName: astr);
procedure arcintegritytest(var Passed: Boolean; Index: Word; FileName: astr);
procedure conva(var Passed: Boolean; FromIndex, ToIndex: Integer; Directory, OldName, NewName: astr);
procedure virusscan(var Passed: Boolean; Path: astr);
procedure loadarc(Index: Byte);
procedure savearc(Index: Byte);

function ExpandArchiveCommand(Command: String; FileName, InputPath, OutputPath: astr): String;

type
  ArchiveTimestampRec = record
    Year, Month, Day, Hour, Minute, Second, Hundredth: Integer;
  end;

var
  PackedTotal, UnpackedTotal: LongInt;
  ArchiveKind: Integer;
  ArchiveEntryCount: Integer;
  ArchiveFlags: Word;
  ArchiveEntryName, ArchiveEntryMethod: String;
  PackedSize, UnpackedSize: LongInt;
  ArchiveReadError, ExternalViewerFound: Boolean;
  ArchiveInput: File;
  ArchiveTimestamp: ArchiveTimestampRec;

implementation

uses
  MISC1, Dos, Doors, DosFile, FileUtil, TimeJunk;

const
  ArchiveKindNames: array[0..6] of String[3] = ('', 'ARC', 'ARJ', 'LZH', 'RAR', 'ZIP', 'ZOO');

procedure loadarc(Index: Byte);
begin
  if (Index = 0) or (Index > 10) then Exit;
  OpenFile(ArchiveFile, $40, SizeOf(ArchiveRec));
  Seek(ArchiveFile, Index - 1);
  Read(ArchiveFile, Common.Archive);
  Close(ArchiveFile);
end;

procedure savearc(Index: Byte);
begin
  if (Index = 0) or (Index > 10) then Exit;
  OpenFile(ArchiveFile, $41, SizeOf(ArchiveRec));
  Seek(ArchiveFile, Index - 1);
  Write(ArchiveFile, Common.Archive);
  Close(ArchiveFile);
end;

function arctype(Extension: astr): Byte;
var
  Index: Integer;
  Found: Byte;
begin
  Found := 0;
  Index := 1;
  while (Index <= 10) and (Found = 0) do
  begin
    loadarc(Index);
    if Common.Archive.Active then
      if Common.Archive.Extension = Extension then Found := Index;
    Inc(Index);
  end;
  arctype := Found;
end;

procedure viewarc(FileName: String);
var
  Index: Integer;
  ShortName, Command: String;

  function blkread(var Buffer; Count: LongInt): Boolean;
  begin
    BlockRead(ArchiveInput, Buffer, Count);
    if IOResult <> 0 then
    begin
      lprintn($30A);
      blkread := True;
      ArchiveReadError := True;
    end
    else blkread := False;
  end;

  function DetectArchive: Integer;
  var
    ArchiveKind: Integer;
    ArcSignature: Byte;
    SignatureText: String[10];
    ArjSignature: Word;
    ArchiveStart, ZooSignature: LongInt;
  begin
    ArchiveKind := 0;
    ArchiveStart := 0;
    Seek(ArchiveInput, 0);
    if not blkread(ArcSignature, 1) then
      if ArcSignature = $1A then ArchiveKind := 1;
    if ArchiveKind = 0 then
    begin
      Seek(ArchiveInput, 0);
      if not blkread(ArjSignature, 2) then
        if ArjSignature = $EA60 then ArchiveKind := 2;
    end;
    if ArchiveKind = 0 then
    begin
      Seek(ArchiveInput, 2);
      if not blkread(SignatureText[1], 3) then
      begin
        SignatureText[0] := #3;
        if SignatureText = '-lh' then ArchiveKind := 3;
      end;
    end;
    if ArchiveKind = 0 then
    begin
      Seek(ArchiveInput, 0);
      if not blkread(SignatureText[1], 7) then
      begin
        SignatureText[0] := #7;
        if SignatureText = 'Rar!'#26#7#0 then ArchiveKind := 4;
      end;
    end;
    if ArchiveKind = 0 then
    begin
      Seek(ArchiveInput, 0);
      if not blkread(SignatureText[1], 2) then
      begin
        SignatureText[0] := #2;
        if SignatureText = 'PK' then ArchiveKind := 5;
      end;
    end;
    if ArchiveKind = 0 then
    begin
      Seek(ArchiveInput, 0);
      if not blkread(SignatureText[1], 3) then
      begin
        SignatureText[0] := #3;
        if SignatureText = 'ZOO' then
        begin
          Seek(ArchiveInput, FilePos(ArchiveInput) + 17);
          if not blkread(ZooSignature, 4) then
            if ZooSignature <> LongInt($FDC4A7DC) then
            begin
              lprintn($309);
              Close(ArchiveInput);
              Exit;
            end;
          if not blkread(ArchiveStart, 4) then ArchiveKind := 6;
        end;
      end;
    end;
    Seek(ArchiveInput, ArchiveStart);
    DetectArchive := ArchiveKind;
  end;


  procedure ListArchive;
  type
    ArcHeaderRec = record
      Name: array[1..13] of Char;
      CSize: LongInt;
      Date, Time, Crc: Word;
      USize: LongInt;
    end;
    ArjHeaderRec = record
      FirstHdrSize, ArjVersion, ArjRequired, HostOS, Flags, Method, FileType,
        GarbleMod: Byte;
      Time, Date: Word;
      CompSize, OrigSize: LongInt;
      OrigCrc: array[1..4] of Byte;
      EntryName, AccessMode, HostData: Word;
    end;
    LzhHeaderRec = record
      HeaderLen, Checksum: Byte;
      Method: array[1..5] of Char;
      CSize, USize: LongInt;
      Time, Date, Attr: Word;
      NameLen: Byte;
    end;
    ZipCentralRec = record
      VersionMade, VersionNeeded, Flags, Method, Time, Date: Word;
      Crc, CSize, USize: LongInt;
      NameLen, ExtraLen, CommentLen, DiskStart, IntAttr: Word;
      ExtAttr, HeaderOffset: LongInt;
    end;
    ZipLocalRec = record
      Version, Flags, Method, Time, Date: Word;
      Crc, CSize, USize: LongInt;
      NameLen, ExtraLen: Word;
    end;
    ZooHeaderRec = record
      Tag: LongInt;
      Typ, Method: Byte;
      Next, Offset: LongInt;
      Date, Time, Crc: Word;
      USize, CSize: LongInt;
      MajorV, MinorV: Char;
      Deleted: Byte;
      Struc: Char;
      Comment: LongInt;
      CmtSize: Word;
      FName: array[1..13] of Char;
      VarDirLen: Integer;
      Tz: Char;
      DirCrc: Word;
    end;
    RarMainRec = record
      HeadCrc: Word;
      HeadType: Byte;
      HeadFlags, HeadSize: Word;
      Reserved1: Word;
      Reserved2: LongInt;
    end;
    RarEntryRec = record
      HeadCrc: Word;
      HeadType: Byte;
      HeadFlags, HeadSize: Word;
      PackSize, UnpSize: LongInt;
      HostOS: Byte;
      FileCrc: LongInt;
      Time, Date: Word;
      UnpVer, Method: Byte;
      NameSize: Word;
      Attr: LongInt;
    end;

    procedure DecodeArchiveTimestamp(DateWord, TimeWord: Word);
    begin
      ArchiveTimestamp.Day := DateWord and $1F;
      ArchiveTimestamp.Month := (DateWord shr 5) and $F;
      ArchiveTimestamp.Year := ((DateWord shr 9) and $7F) + 1980;
      ArchiveTimestamp.Minute := (TimeWord shr 5) and $3F;
      ArchiveTimestamp.Hour := (TimeWord shr 11) and $1F;
      ArchiveTimestamp.Hundredth := 0;
      ArchiveTimestamp.Second := 0;
      while ArchiveTimestamp.Month > 12 do Dec(ArchiveTimestamp.Month);
      while ArchiveTimestamp.Hour > 23 do Dec(ArchiveTimestamp.Hour);
      while ArchiveTimestamp.Minute > 59 do Dec(ArchiveTimestamp.Minute);
    end;

    procedure ShowArchiveEntry;
    var
      ReservedLocals: array[1..6] of Byte; { Preserve the original ratio offset. }
      Ratio: LongInt;
      Stamp: DateTimeRec;
    begin
      if UnpackedSize = 0 then Ratio := 0
      else Ratio := PackedSize * 100 div UnpackedSize;
      if Ratio > 99 then Ratio := 99;
      clearparams;
      setparam(2, cstrl(UnpackedSize));
      setparam(3, cstrl(PackedSize));
      setparam(4, cstrl(Ratio));
      setparam(5, ArchiveEntryMethod);
      Stamp.Year := ArchiveTimestamp.Year;
      Stamp.Month := ArchiveTimestamp.Month;
      Stamp.Day := ArchiveTimestamp.Day;
      Stamp.Hour := ArchiveTimestamp.Hour;
      Stamp.Min := ArchiveTimestamp.Minute;
      setparam(6, unix2fmt(dt2unix(Stamp), ThisUser.datefmt));
      setparam(7, strftime('%I:%n%p', Stamp));
      setparam(1, ArchiveEntryName);
      lprintacr(LangStr($2FA));
      Inc(PackedTotal, PackedSize);
      Inc(UnpackedTotal, UnpackedSize);
      Inc(ArchiveEntryCount);
    end;

    procedure ShowArchiveTotals;
    var
      Ratio: LongInt;
    begin
      if UnpackedTotal = 0 then Ratio := 0
      else Ratio := PackedTotal * 100 div UnpackedTotal;
      if Ratio > 99 then Ratio := 99;
      clearparams;
      setparam(2, cstrl(UnpackedTotal));
      setparam(3, cstrl(PackedTotal));
      setparam(4, cstrl(Ratio));
      setparam(5, cstrl(ArchiveEntryCount));
      setparam(1, cstrl(ArchiveEntryCount) + ' ' +
        aonoff(ArchiveEntryCount = 1, LangStr($5A), LangStr($5B)));
      lprintacr(LangStr($2FB));
      lprintacr(LangStr($2FC));
    end;

    procedure ListArcEntries;
    var
      Index: Integer;
      Marker: Char;
      Kind: Byte;
      NewFormat: Boolean;
      Header: ArcHeaderRec;
    begin
      NewFormat := False;
      while not HangUp do
      begin
        if blkread(Marker, 1) then Exit;
        if Marker <> #26 then
        begin
          lprintn($309);
          Exit;
        end;
        if blkread(Kind, 1) then Exit;
        if Kind >= $14 then NewFormat := True;
        case Kind of
          0: Exit;
          1, 2: ArchiveEntryMethod := '   ---';
          3: ArchiveEntryMethod := 'Packed';
          4: ArchiveEntryMethod := 'Squeezed';
          5, 6, 7: ArchiveEntryMethod := 'crunched';
          8: ArchiveEntryMethod := 'Crunched';
          9: ArchiveEntryMethod := 'Squashed';
          10: if NewFormat then ArchiveEntryMethod := 'Trimmed'
              else ArchiveEntryMethod := 'Crushed';
          11: ArchiveEntryMethod := 'Distilled';
          $14: ArchiveEntryMethod := 'ArcInfo';
          $15: ArchiveEntryMethod := 'FileInfo';
          $16: ArchiveEntryMethod := 'SysInfo';
          $1E: ArchiveEntryMethod := 'Directory';
        else
          ArchiveEntryMethod := 'Unknown!';
        end;
        if blkread(Header, 23) then Exit;
        if Kind > 1 then
          if blkread(Header.USize, 4) then Exit;
        if Kind in [1, $14..$1D] then Header.USize := Header.CSize;
        Index := 1;
        while Header.Name[Index] <> #0 do
        begin
          ArchiveEntryName[Index] := Header.Name[Index];
          Inc(Index);
        end;
        ArchiveEntryName[0] := Chr(Index - 1);
        DecodeArchiveTimestamp(Header.Date, Header.Time);
        PackedSize := Header.CSize;
        UnpackedSize := Header.USize;
        ShowArchiveEntry;
        Seek(ArchiveInput, FilePos(ArchiveInput) + Header.CSize);
      end;
    end;

    procedure ListArjEntries;
    var
      Index: Integer;
      Ch: Char;
      Magic, HeaderSize, ExtSize: Word;
      HeaderCrc: LongInt;
      Hdr: ArjHeaderRec;
      Done: Boolean;
    begin
      repeat
        if blkread(Magic, 2) then Exit;
        if Magic <> $EA60 then
        begin
          lprintn($309);
          ArchiveReadError := True;
          Exit;
        end;
        if blkread(HeaderSize, 2) then Exit;
        if HeaderSize = 0 then Exit;
        if blkread(Hdr, $1E) then Exit;
        Seek(ArchiveInput, FilePos(ArchiveInput) + (Hdr.FirstHdrSize - $1E));
        Index := 1;
        Done := False;
        while not Done do
        begin
          if blkread(Ch, 1) then Exit;
          if Ch = #0 then Done := True
          else
          begin
            ArchiveEntryName[Index] := Ch;
            Inc(Index);
            if Index > 255 then Done := True;
          end;
        end;
        ArchiveEntryName[0] := Chr(Index - 1);
        while Ch <> #0 do
          if blkread(Ch, 1) then Exit;
        repeat
          if blkread(Ch, 1) then Exit;
        until Ch = #0;
        if blkread(HeaderCrc, 4) then Exit;
        if blkread(ExtSize, 2) then Exit;
        if ExtSize > 0 then Seek(ArchiveInput, FilePos(ArchiveInput) + ExtSize + 4);
        case Hdr.Method of
          0: ArchiveEntryMethod := '   ---';
          1: ArchiveEntryMethod := 'Method 1';
          2: ArchiveEntryMethod := 'Method 2';
          3: ArchiveEntryMethod := 'Method 3';
          4: ArchiveEntryMethod := 'Method 4';
        else
          ArchiveEntryMethod := 'Unknown!';
        end;
        DecodeArchiveTimestamp(Hdr.Date, Hdr.Time);
        PackedSize := Hdr.CompSize;
        UnpackedSize := Hdr.OrigSize;
        if Hdr.FileType = 0 then
        begin
          ShowArchiveEntry;
          Seek(ArchiveInput, FilePos(ArchiveInput) + Hdr.CompSize);
        end;
      until False;
    end;

    procedure ListLzhEntries;
    var
      Ch: Char;
      Unused: array[1..253] of Byte; { unused in the original frame }
      Signature: String[3];
      Hdr: LzhHeaderRec;
    begin
      while not HangUp do
      begin
        if blkread(Ch, 1) then Exit;
        if Ch = #0 then Exit;
        Seek(ArchiveInput, FilePos(ArchiveInput) - 1);
        if blkread(Hdr, $16) then Exit;
        Signature[0] := #3;
        Signature[1] := Hdr.Method[1];
        Signature[2] := Hdr.Method[2];
        Signature[3] := Hdr.Method[3];
        if Signature <> '-lh' then
        begin
          lprintn($309);
          ArchiveReadError := True;
          Exit;
        end;
        if blkread(ArchiveEntryName[1], Hdr.NameLen) then Exit;
        ArchiveEntryName[0] := Chr(Hdr.NameLen);
        if Hdr.HeaderLen - Hdr.NameLen >= $16 then
          Seek(ArchiveInput, FilePos(ArchiveInput) + 2);
        DecodeArchiveTimestamp(Hdr.Date, Hdr.Time);
        case Hdr.Method[4] of
          '0': ArchiveEntryMethod := '   ---';
          '1', '5': ArchiveEntryMethod := 'Frozen';
        else
          ArchiveEntryMethod := 'Unknown!';
        end;
        PackedSize := Hdr.CSize;
        UnpackedSize := Hdr.USize;
        ShowArchiveEntry;
        Seek(ArchiveInput, FilePos(ArchiveInput) + (Hdr.HeaderLen - Hdr.NameLen - $16));
        Seek(ArchiveInput, FilePos(ArchiveInput) + Hdr.CSize);
      end;
    end;

    procedure ListZipEntries;
    var
      Signature, Skip: LongInt;
      Central: ZipCentralRec;
      LocalHdr: ZipLocalRec;
    begin
      if blkread(Signature, 4) then Exit;
      if Signature = $06054B50 then Exit;
      while Signature <> $02014B50 do
      begin
        if blkread(LocalHdr, $1A) then Exit;
        Skip := LocalHdr.NameLen + LocalHdr.CSize + LocalHdr.ExtraLen;
        Seek(ArchiveInput, FilePos(ArchiveInput) + Skip);
        if blkread(Signature, 4) then Exit;
      end;
      while Signature = $02014B50 do
      begin
        if blkread(Central, $2A) then Exit;
        if blkread(ArchiveEntryName[1], Central.NameLen) then Exit;
        ArchiveEntryName[0] := Chr(Central.NameLen);
        Seek(ArchiveInput, FilePos(ArchiveInput) + Central.ExtraLen + Central.CommentLen);
        DecodeArchiveTimestamp(Central.Date, Central.Time);
        PackedSize := Central.CSize;
        UnpackedSize := Central.USize;
        case Central.Method of
          0: ArchiveEntryMethod := '   ---';
          1: ArchiveEntryMethod := 'Shrunk';
          2: ArchiveEntryMethod := 'Reduced 1';
          3: ArchiveEntryMethod := 'Reduced 2';
          4: ArchiveEntryMethod := 'Reduced 3';
          5: ArchiveEntryMethod := 'Reduced 4';
          6: ArchiveEntryMethod := 'Imploded';
          7: ArchiveEntryMethod := 'Tokenized';
          8: ArchiveEntryMethod := 'Deflated';
        else
          ArchiveEntryMethod := 'Unknown!';
        end;
        ShowArchiveEntry;
        if blkread(Signature, 4) then Exit;
      end;
      if Signature <> $06054B50 then
      begin
        lprintn($309);
        ArchiveReadError := True;
      end;
    end;

    procedure ListZooEntries;
    var
      Index: Integer;
      NameLen, DirLen: Byte;
      Unused: ArchiveTimestampRec; { unused in the original frame }
      Zoo: ZooHeaderRec;
    begin
      while not HangUp do
      begin
        if blkread(Zoo, $38) then Exit;
        if Zoo.Tag <> LongInt($FDC4A7DC) then
        begin
          lprintn($309);
          ArchiveReadError := True;
          Exit;
        end;
        if Zoo.Next = 0 then Exit;
        if blkread(NameLen, 1) then Exit;
        if blkread(DirLen, 1) then Exit;
        ArchiveEntryName := '';
        if NameLen > 0 then
        begin
          if blkread(ArchiveEntryName[1], NameLen) then Exit;
          ArchiveEntryName[0] := Chr(NameLen);
        end
        else if DirLen > 0 then
        begin
          if blkread(ArchiveEntryName[1], DirLen) then Exit;
          ArchiveEntryName[0] := Chr(DirLen);
          if ArchiveEntryName[DirLen] <> '/' then
            ArchiveEntryName := ArchiveEntryName + '/';
        end;
        if NameLen = 0 then
        begin
          Index := 1;
          while Zoo.FName[Index] <> #0 do
          begin
            ArchiveEntryName := ArchiveEntryName + Zoo.FName[Index];
            Inc(Index);
          end;
        end;
        DecodeArchiveTimestamp(Zoo.Date, Zoo.Time);
        PackedSize := Zoo.CSize;
        UnpackedSize := Zoo.USize;
        case Zoo.Method of
          0: ArchiveEntryMethod := '   ---';
          1: ArchiveEntryMethod := 'Crunched';
        else
          ArchiveEntryMethod := 'Unknown!';
        end;
        if Zoo.Deleted = 0 then ShowArchiveEntry;
        Seek(ArchiveInput, Zoo.Next);
      end;
    end;

    procedure ListRarEntries;
    var
      MainHdr: RarMainRec;
      Entry: RarEntryRec;
      AddSize: LongInt;
      Name: String;
    begin
      if blkread(MainHdr, $0D) then Exit;
      Seek(ArchiveInput, FilePos(ArchiveInput) + MainHdr.HeadSize - $0D);
      while (not Eof(ArchiveInput)) and (not HangUp) do
      begin
        if blkread(Entry, 7) then Exit;
        if Entry.HeadType = $74 then
        begin
          if blkread(Entry.PackSize, $19) then Exit;
          if blkread(Name[1], Entry.NameSize) then Exit;
          Name[0] := Chr(Entry.NameSize);
          Seek(ArchiveInput, FilePos(ArchiveInput) + Entry.HeadSize + Entry.PackSize
            - $20 - Entry.NameSize);
          DecodeArchiveTimestamp(Entry.Date, Entry.Time);
          ArchiveEntryName := Name;
          PackedSize := Entry.PackSize;
          UnpackedSize := Entry.UnpSize;
          case Entry.Method of
            $30: ArchiveEntryMethod := '   ---';
            $31: ArchiveEntryMethod := 'Fastest';
            $32: ArchiveEntryMethod := 'Fast';
            $33: ArchiveEntryMethod := 'Normal';
            $34: ArchiveEntryMethod := 'Good';
            $35: ArchiveEntryMethod := 'Best';
          end;
          ShowArchiveEntry;
        end
        else
        begin
          Seek(ArchiveInput, FilePos(ArchiveInput) + Entry.HeadSize - 7);
          if (Entry.HeadFlags and $8000) = $8000 then
          begin
            if blkread(AddSize, 4) then Exit;
            Seek(ArchiveInput, FilePos(ArchiveInput) + AddSize);
          end;
        end;
      end;
    end;

  begin
    setparam(2, ArchiveKindNames[ArchiveKind]);
    ArchiveReadError := False;
    PackedTotal := 0;
    UnpackedTotal := 0;
    ArchiveEntryCount := 0;
    lprintn($2F7);
    lprintn($2F8);
    lprintn($2F9);
    case ArchiveKind of
      1: ListArcEntries;
      2: ListArjEntries;
      3: ListLzhEntries;
      5: ListZipEntries;
      6: ListZooEntries;
      4: ListRarEntries;
    end;
    if not ArchiveReadError then ShowArchiveTotals;
    Close(ArchiveInput);
  end;

  procedure ShowGifDetails(Name: astr);
  var
    Kind: String[7];
    Width, Height, Colors: Word;
  begin
    getgifspecs(Name, Width, Height, Colors, Kind);
    setparam(2, Kind);
    setparam(3, cstrl(Width) + 'x' + cstrl(Height));
    setparam(4, cstrl(Colors));
    if Kind = 'NOTGIF' then lprintacr(LangStr($2FD))
    else
    begin
      lprintacr(LangStr($2FE));
      lprintacr(LangStr($2FF));
      lprintacr(LangStr($300));
      lprintacr(LangStr($301));
    end;
  end;

begin
  nl;
  ShortName := stripname(FileName);
  clearparams;
  setparam(1, ShortName);
  if not exist(FileName) then
  begin
    lprintn($302);
    Exit;
  end;
  Assign(ArchiveInput, FileName);
  OpenFile(ArchiveInput, $40, 1);
  if IOResult <> 0 then
  begin
    lprintn($303);
    Exit;
  end;
  if istextext(FileName) then
  begin
    Close(ArchiveInput);
    if Config.textview then
    begin
      allowmci := False;
      printf(FileName);
      allowmci := True;
    end
    else lprintn($30B);
    Exit;
  end;
  if isgifext(FileName) then
  begin
    Close(ArchiveInput);
    ShowGifDetails(FileName);
    Exit;
  end;
  ExternalViewerFound := False;
  for Index := 1 to 10 do
  begin
    loadarc(Index);
    if Common.Archive.Active then
      if Common.Archive.Extension = Copy(FileName, Length(FileName) - 2, 3) then
        if Common.Archive.View <> '' then
        begin
          ArchiveKind := Index;
          ExternalViewerFound := True;
        end;
  end;
  if not ExternalViewerFound then
  begin
    ArchiveKind := DetectArchive;
    if ArchiveKind = 0 then
    begin
      Close(ArchiveInput);
      lprintn($304);
      Exit;
    end
    else ListArchive;
    Exit;
  end;
  Close(ArchiveInput);
  lprintn($305);
  loadarc(ArchiveKind);
  Command := mci(Command);
  Command := substitute(Config.ArcPath + Common.Archive.View, '~AF', FileName);
  if Common.Archive.ViewCapture then Command := Command + ' > TGTEMP.CAP';
  shelldos(False, Config.SwapOnArchive, Command, '', '', Index);
  if Index <> 0 then
  begin
    lprintn($306);
    Exit;
  end;
  pfl(ConfigDir + '\TGTEMP1.CAP');
  kill(ConfigDir + '\TGTEMP1.CAP');
end;

function ExpandArchiveCommand(Command: String; FileName, InputPath, OutputPath: astr): String;
begin
  Command := mci(Command);
  Command := substitute(Command, '~AF', FileName);
  Command := substitute(Command, '~AI', InputPath);
  ExpandArchiveCommand := substitute(Command, '~AP', OutputPath);
end;

procedure arcdecomp(var Passed: Boolean; Index: Integer; FileName, Pattern, Destination: astr; ReportError: Boolean);
var
  ErrorLevel: Integer;
  Command: String;
begin
  loadarc(Index);
  Command := ExpandArchiveCommand(Config.ArcPath + Common.Archive.Decompress, FileName, Destination, Pattern);
  shelldos(True, Config.SwapOnArchive, Command, Pattern,
    'Decompressing ' + FileName + ' . . .', ErrorLevel);
  Passed := Common.Archive.Success = ErrorLevel;
  if (not Passed) and ReportError then
    syslog('Archive "' + FileName + '" - Errors during decompression (EL=' +
      cstrl(ErrorLevel) + ')!');
end;

procedure arccomp(var Passed: Boolean; Index: Integer; FileName, Pattern: astr);
var
  Command: String;
  ErrorLevel: Integer;
begin
  loadarc(Index);
  Command := ExpandArchiveCommand(Config.ArcPath + Common.Archive.Compress, FileName, Pattern, '');
  shelldos(True, Config.SwapOnArchive, Command, '',
    'Compressing ' + FileName + ' . . .', ErrorLevel);
  Passed := Common.Archive.Success = ErrorLevel;
  if (not Passed) then
    syslog('Archive "' + FileName + '" - Errors during compression (EL=' +
      cstrl(ErrorLevel) + ')!');
end;

procedure arccomment(var Passed: Boolean; Index: Word; FileName: astr);
var
  Command: String;
  ErrorLevel: Integer;
begin
  loadarc(Byte(Index));
  Command := ExpandArchiveCommand(Config.ArcPath + Common.Archive.Comment, FileName, '', '');
  shelldos(True, Config.SwapOnArchive, Command, '',
    'Updating archive comment for ' + FileName + ' . . .', ErrorLevel);
  Passed := Common.Archive.Success = ErrorLevel;
  if (not Passed) then
    syslog('Archive "' + FileName + '" - Errors during comment update (EL=' +
      cstrl(ErrorLevel) + ')!');
end;

procedure arcintegritytest(var Passed: Boolean; Index: Word; FileName: astr);
var
  Command: String;
  ErrorLevel: Integer;
begin
  loadarc(Byte(Index));
  Command := ExpandArchiveCommand(Config.ArcPath + Common.Archive.Test, FileName, '', '');
  shelldos(True, Config.SwapOnArchive, Command, '',
    'Testing archive ' + FileName + ' . . .', ErrorLevel);
  Passed := Common.Archive.Success = ErrorLevel;
  if (not Passed) then
    syslog('Archive "' + FileName + '" - Integrity test error ' +
      cstrl(ErrorLevel) + '!');
end;

procedure virusscan(var Passed: Boolean; Path: astr);
var
  Command: String;
  ErrorLevel: Integer;
begin
  Command := ExpandArchiveCommand(Config.VirusScanner, Path, '', '');
  shelldos(True, Config.SwapOnArchive, Command, '',
    'Virus scanning file ' + Path + ' . . .', ErrorLevel);
  Passed := Config.PassedErrLvl = ErrorLevel;
end;

procedure conva(var Passed: Boolean; FromIndex, ToIndex: Integer; Directory, OldName, NewName: astr);
var
  InputFile: File;
  SavedName, DriveDir, BaseName, Extension: astr;
  SameFormat: Boolean;
begin
  SameFormat := FromIndex = ToIndex;
  if SameFormat then
  begin
    FSplit(OldName, DriveDir, BaseName, Extension);
    SavedName := BaseName + '.#$%';
  end;
  purgedir(ConfigDir + '\ARC\', '*.*');
  arcdecomp(Passed, FromIndex, Directory + OldName,
    ConfigDir + '\ARC', '*.*', True);
  if not Passed then
    lprintn($307)
  else
  begin
    if SameFormat then
    begin
      Assign(InputFile, Directory + OldName);
      Rename(InputFile, Directory + SavedName);
    end;
    arccomp(Passed, ToIndex, Directory + NewName, ConfigDir + '\ARC\*.*');
    if not Passed then
    begin
      lprintn($308);
      if SameFormat then
      begin
        Assign(InputFile, Directory + SavedName);
        Rename(InputFile, Directory + OldName);
      end;
    end
    else
      kill(Directory + SavedName);
    if not exist(Directory + NewName) then Passed := False;
  end;
  purgedir(ConfigDir + '\ARC\', '*.*');
end;

function listarctypes: String;
var
  Extensions: String;
  Index: Integer;
begin
  Extensions := '';
  for Index := 1 to 10 do
  begin
    loadarc(Index);
    if Common.Archive.Active then Extensions := Extensions + Common.Archive.Extension + ' ';
  end;
  listarctypes := Extensions;
end;

end.
