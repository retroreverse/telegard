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
    Year, Month, Day, Hour, Minute, Second, Hundredth: Integer;  { +0x00 Year through hundredth in ArchiveTimestampRec }
  end;

var
  PackedTotal, UnpackedTotal: LongInt;  { Packed total and unpacked total }
  ArchiveKind: Integer;  { Archive kind in ARCVIEW }
  ArchiveEntryCount: Integer;  { Archive entry count in ARCVIEW }
  ArchiveFlags: Word;  { Archive flags in ARCVIEW }
  ArchiveEntryName, ArchiveEntryMethod: String;  { Archive entry name and archive entry method }
  PackedSize, UnpackedSize: LongInt;  { Packed size and unpacked size }
  ArchiveReadError, ExternalViewerFound: Boolean;  { Archive read error and external viewer found flag }
  ArchiveInput: File;  { Binary file handle }
  ArchiveTimestamp: ArchiveTimestampRec;  { Working ArchiveTimestampRec record }

implementation

uses
  MISC1, Dos, Doors, DosFile, FileUtil, TimeJunk;

const
  ArchiveKindNames: array[0..6] of String[3] = ('', 'ARC', 'ARJ', 'LZH', 'RAR', 'ZIP', 'ZOO');

{ Load the selected archive definition. }
procedure loadarc(Index: Byte);
begin
  if (Index = 0) or (Index > 10) then Exit;
  OpenFile(ArchiveFile, 64, SizeOf(ArchiveRec));
  Seek(ArchiveFile, Index - 1);
  Read(ArchiveFile, Common.Archive);
  Close(ArchiveFile);
end;

{ Store the selected archive definition. }
procedure savearc(Index: Byte);
begin
  if (Index = 0) or (Index > 10) then Exit;
  OpenFile(ArchiveFile, 65, SizeOf(ArchiveRec));
  Seek(ArchiveFile, Index - 1);
  Write(ArchiveFile, Common.Archive);
  Close(ArchiveFile);
end;

{ Identify the archive format. }
function arctype(Extension: astr): Byte;
var
  Index: Integer;  { Index for arctype }
  Found: Byte;  { Indicates a matching entry }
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

{ Access TGTEMP.CAP and TGTEMP1.CAP. }
procedure viewarc(FileName: String);
var
  Index: Integer;
  ShortName, Command: String;  { Short name and command for viewarc }

  { Update ArchiveReadError for viewarc. }
  function blkread(var Buffer; Count: LongInt): Boolean;
  begin
    BlockRead(ArchiveInput, Buffer, Count);
    if IOResult <> 0 then
    begin
      lprintn(778);
      blkread := True;
      ArchiveReadError := True;
    end
    else blkread := False;
  end;

  { Return ArchiveKind after calling lprintn. }
  function DetectArchive: Integer;
  var
    ArchiveKind: Integer;  { Archive kind for DetectArchive }
    ArcSignature: Byte;  { Arc signature for DetectArchive }
    SignatureText: String[10];  { Signature text for DetectArchive }
    ArjSignature: Word;  { Arj signature for DetectArchive }
    ArchiveStart, ZooSignature: LongInt;  { Archive start and zoo signature for DetectArchive }
  begin
    ArchiveKind := 0;
    ArchiveStart := 0;
    Seek(ArchiveInput, 0);
    if not blkread(ArcSignature, 1) then
      if ArcSignature = 26 then ArchiveKind := 1;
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
              lprintn(777);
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


  { List archive and update ArchiveReadError. }
  procedure ListArchive;
  type
    ArcHeaderRec = record
      Name: array[1..13] of Char;  { +0x00 Name entries in ArcHeaderRec }
      CSize: LongInt;  { C size in ArcHeaderRec }
      Date, Time, Crc: Word;  { Date, time and CRC in ArcHeaderRec }
      USize: LongInt;  { U size in ArcHeaderRec }
    end;
    ArjHeaderRec = record
      FirstHdrSize, ArjVersion, ArjRequired, HostOS, Flags, Method, FileType,  { First header size, arj version, arj required, host os, flags, method and file type in ArjHeaderRec }
        GarbleMod: Byte;  { Garble mod in ArjHeaderRec }
      Time, Date: Word;  { Time and date in ArjHeaderRec }
      CompSize, OrigSize: LongInt;  { Comp size and orig size in ArjHeaderRec }
      OrigCrc: array[1..4] of Byte;  { Orig CRC entries in ArjHeaderRec }
      EntryName, AccessMode, HostData: Word;  { Entry name, access mode and host data in ArjHeaderRec }
    end;
    LzhHeaderRec = record
      HeaderLen, Checksum: Byte;  { +0x00 Header length and checksum in LzhHeaderRec }
      Method: array[1..5] of Char;  { Method entries in LzhHeaderRec }
      CSize, USize: LongInt;  { C size and u size in LzhHeaderRec }
      Time, Date, Attr: Word;  { Time, date and attribute in LzhHeaderRec }
      NameLen: Byte;  { Name length in LzhHeaderRec }
    end;
    ZipCentralRec = record
      VersionMade, VersionNeeded, Flags, Method, Time, Date: Word;  { +0x00 Version made through date in ZipCentralRec }
      Crc, CSize, USize: LongInt;  { CRC, c size and u size in ZipCentralRec }
      NameLen, ExtraLen, CommentLen, DiskStart, IntAttr: Word;  { Name length, extra length, comment length, disk start and int attribute in ZipCentralRec }
      ExtAttr, HeaderOffset: LongInt;  { Extension attribute and header offset in ZipCentralRec }
    end;
    ZipLocalRec = record
      Version, Flags, Method, Time, Date: Word;  { +0x00 Version, flags, method, time and date in ZipLocalRec }
      Crc, CSize, USize: LongInt;  { CRC, c size and u size in ZipLocalRec }
      NameLen, ExtraLen: Word;  { Name length and extra length in ZipLocalRec }
    end;
    ZooHeaderRec = record
      Tag: LongInt;  { +0x00 Tag in ZooHeaderRec }
      Typ, Method: Byte;  { Typ and method in ZooHeaderRec }
      Next, Offset: LongInt;  { Next and offset in ZooHeaderRec }
      Date, Time, Crc: Word;  { Date, time and CRC in ZooHeaderRec }
      USize, CSize: LongInt;  { U size and c size in ZooHeaderRec }
      MajorV, MinorV: Char;  { Major v and minor v in ZooHeaderRec }
      Deleted: Byte;  { Deleted in ZooHeaderRec }
      Struc: Char;  { Struc in ZooHeaderRec }
      Comment: LongInt;  { Comment in ZooHeaderRec }
      CmtSize: Word;  { Cmt size in ZooHeaderRec }
      FName: array[1..13] of Char;  { F name entries in ZooHeaderRec }
      VarDirLen: Integer;  { Var directory length in ZooHeaderRec }
      Tz: Char;  { Tz in ZooHeaderRec }
      DirCrc: Word;  { Directory CRC in ZooHeaderRec }
    end;
    RarMainRec = record
      HeadCrc: Word;  { +0x00 Head CRC in RarMainRec }
      HeadType: Byte;  { Head type in RarMainRec }
      HeadFlags, HeadSize: Word;  { Head flags and head size in RarMainRec }
      Reserved1: Word;  { Reserved space in RarMainRec }
      Reserved2: LongInt;  { Reserved space in RarMainRec }
    end;
    RarEntryRec = record
      HeadCrc: Word;  { +0x00 Head CRC in RarEntryRec }
      HeadType: Byte;  { Head type in RarEntryRec }
      HeadFlags, HeadSize: Word;  { Head flags and head size in RarEntryRec }
      PackSize, UnpSize: LongInt;  { Pack size and unp size in RarEntryRec }
      HostOS: Byte;  { Host os in RarEntryRec }
      FileCrc: LongInt;  { File CRC in RarEntryRec }
      Time, Date: Word;  { Time and date in RarEntryRec }
      UnpVer, Method: Byte;  { Unp ver and method in RarEntryRec }
      NameSize: Word;  { Name size in RarEntryRec }
      Attr: LongInt;  { Attribute in RarEntryRec }
    end;

    { Decode archive timestamp and update ArchiveTimestamp.Day. }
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

    { Show archive entry and update Ratio. }
    procedure ShowArchiveEntry;
    var
      ReservedLocals: array[1..6] of Byte; { Preserve the original ratio offset. }
      Ratio: LongInt;  { Ratio for ShowArchiveEntry }
      Stamp: DateTimeRec;  { Working DateTimeRec record }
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
      lprintacr(LangStr(762));
      Inc(PackedTotal, PackedSize);
      Inc(UnpackedTotal, UnpackedSize);
      Inc(ArchiveEntryCount);
    end;

    { Show archive totals and update Ratio. }
    procedure ShowArchiveTotals;
    var
      Ratio: LongInt;  { Ratio for ShowArchiveTotals }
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
        aonoff(ArchiveEntryCount = 1, LangStr(90), LangStr(91)));
      lprintacr(LangStr(763));
      lprintacr(LangStr(764));
    end;

    { List arc entries and update NewFormat. }
    procedure ListArcEntries;
    var
      Index: Integer;  { Index into Name }
      Marker: Char;  { Marker for ListArcEntries }
      Kind: Byte;  { Kind for ListArcEntries }
      NewFormat: Boolean;  { New format flag for ListArcEntries }
      Header: ArcHeaderRec;  { Working ArcHeaderRec record }
    begin
      NewFormat := False;
      while not HangUp do
      begin
        if blkread(Marker, 1) then Exit;
        if Marker <> #26 then
        begin
          lprintn(777);
          Exit;
        end;
        if blkread(Kind, 1) then Exit;
        if Kind >= 20 then NewFormat := True;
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
          20: ArchiveEntryMethod := 'ArcInfo';
          21: ArchiveEntryMethod := 'FileInfo';
          22: ArchiveEntryMethod := 'SysInfo';
          30: ArchiveEntryMethod := 'Directory';
        else
          ArchiveEntryMethod := 'Unknown!';
        end;
        if blkread(Header, 23) then Exit;
        if Kind > 1 then
          if blkread(Header.USize, 4) then Exit;
        if Kind in [1, 20..29] then Header.USize := Header.CSize;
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

    { List arj entries and update ArchiveReadError. }
    procedure ListArjEntries;
    var
      Index: Integer;  { Index into ArchiveEntryName }
      Ch: Char;
      Magic, HeaderSize, ExtSize: Word;  { Magic, header size and extension size for ListArjEntries }
      HeaderCrc: LongInt;  { Header CRC for ListArjEntries }
      Hdr: ArjHeaderRec;  { Working ArjHeaderRec record }
      Done: Boolean;  { Signals completion of the loop }
    begin
      repeat
        if blkread(Magic, 2) then Exit;
        if Magic <> $EA60 then
        begin
          lprintn(777);
          ArchiveReadError := True;
          Exit;
        end;
        if blkread(HeaderSize, 2) then Exit;
        if HeaderSize = 0 then Exit;
        if blkread(Hdr, 30) then Exit;
        Seek(ArchiveInput, FilePos(ArchiveInput) + (Hdr.FirstHdrSize - 30));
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

    { List lzh entries and update ArchiveReadError. }
    procedure ListLzhEntries;
    var
      Ch: Char;
      Unused: array[1..253] of Byte; { unused in the original frame }
      Signature: String[3];  { Signature for ListLzhEntries }
      Hdr: LzhHeaderRec;  { Working LzhHeaderRec record }
    begin
      while not HangUp do
      begin
        if blkread(Ch, 1) then Exit;
        if Ch = #0 then Exit;
        Seek(ArchiveInput, FilePos(ArchiveInput) - 1);
        if blkread(Hdr, 22) then Exit;
        Signature[0] := #3;
        Signature[1] := Hdr.Method[1];
        Signature[2] := Hdr.Method[2];
        Signature[3] := Hdr.Method[3];
        if Signature <> '-lh' then
        begin
          lprintn(777);
          ArchiveReadError := True;
          Exit;
        end;
        if blkread(ArchiveEntryName[1], Hdr.NameLen) then Exit;
        ArchiveEntryName[0] := Chr(Hdr.NameLen);
        if Hdr.HeaderLen - Hdr.NameLen >= 22 then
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
        Seek(ArchiveInput, FilePos(ArchiveInput) + (Hdr.HeaderLen - Hdr.NameLen - 22));
        Seek(ArchiveInput, FilePos(ArchiveInput) + Hdr.CSize);
      end;
    end;

    { List zip entries and update Skip. }
    procedure ListZipEntries;
    var
      Signature, Skip: LongInt;  { Signature and skip for ListZipEntries }
      Central: ZipCentralRec;  { Working ZipCentralRec record }
      LocalHdr: ZipLocalRec;  { Working ZipLocalRec record }
    begin
      if blkread(Signature, 4) then Exit;
      if Signature = $06054B50 then Exit;
      while Signature <> $02014B50 do
      begin
        if blkread(LocalHdr, 26) then Exit;
        Skip := LocalHdr.NameLen + LocalHdr.CSize + LocalHdr.ExtraLen;
        Seek(ArchiveInput, FilePos(ArchiveInput) + Skip);
        if blkread(Signature, 4) then Exit;
      end;
      while Signature = $02014B50 do
      begin
        if blkread(Central, 42) then Exit;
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
        lprintn(777);
        ArchiveReadError := True;
      end;
    end;

    { List zoo entries and update ArchiveReadError. }
    procedure ListZooEntries;
    var
      Index: Integer;  { Index into FName }
      NameLen, DirLen: Byte;  { Name length and directory length for ListZooEntries }
      Unused: ArchiveTimestampRec; { unused in the original frame }
      Zoo: ZooHeaderRec;  { Record position for ArchiveInput }
    begin
      while not HangUp do
      begin
        if blkread(Zoo, 56) then Exit;
        if Zoo.Tag <> LongInt($FDC4A7DC) then
        begin
          lprintn(777);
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

    { List rar entries and update ArchiveEntryName. }
    procedure ListRarEntries;
    var
      MainHdr: RarMainRec;  { Working RarMainRec record }
      Entry: RarEntryRec;  { Working RarEntryRec record }
      AddSize: LongInt;  { Add size for ListRarEntries }
      Name: String;  { Name for ListRarEntries }
    begin
      if blkread(MainHdr, 13) then Exit;
      Seek(ArchiveInput, FilePos(ArchiveInput) + MainHdr.HeadSize - 13);
      while (not Eof(ArchiveInput)) and (not HangUp) do
      begin
        if blkread(Entry, 7) then Exit;
        if Entry.HeadType = 116 then
        begin
          if blkread(Entry.PackSize, 25) then Exit;
          if blkread(Name[1], Entry.NameSize) then Exit;
          Name[0] := Chr(Entry.NameSize);
          Seek(ArchiveInput, FilePos(ArchiveInput) + Entry.HeadSize + Entry.PackSize
            - 32 - Entry.NameSize);
          DecodeArchiveTimestamp(Entry.Date, Entry.Time);
          ArchiveEntryName := Name;
          PackedSize := Entry.PackSize;
          UnpackedSize := Entry.UnpSize;
          case Entry.Method of
            48: ArchiveEntryMethod := '   ---';
            49: ArchiveEntryMethod := 'Fastest';
            50: ArchiveEntryMethod := 'Fast';
            51: ArchiveEntryMethod := 'Normal';
            52: ArchiveEntryMethod := 'Good';
            53: ArchiveEntryMethod := 'Best';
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
    lprintn(759);
    lprintn(760);
    lprintn(761);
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

  { Show gif details using getgifspecs. }
  procedure ShowGifDetails(Name: astr);
  var
    Kind: String[7];  { Kind for ShowGifDetails }
    Width, Height, Colors: Word;  { Width, height and colors for ShowGifDetails }
  begin
    getgifspecs(Name, Width, Height, Colors, Kind);
    setparam(2, Kind);
    setparam(3, cstrl(Width) + 'x' + cstrl(Height));
    setparam(4, cstrl(Colors));
    if Kind = 'NOTGIF' then lprintacr(LangStr(765))
    else
    begin
      lprintacr(LangStr(766));
      lprintacr(LangStr(767));
      lprintacr(LangStr(768));
      lprintacr(LangStr(769));
    end;
  end;

begin
  nl;
  ShortName := stripname(FileName);
  clearparams;
  setparam(1, ShortName);
  if not exist(FileName) then
  begin
    lprintn(770);
    Exit;
  end;
  Assign(ArchiveInput, FileName);
  OpenFile(ArchiveInput, 64, 1);
  if IOResult <> 0 then
  begin
    lprintn(771);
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
    else lprintn(779);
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
      lprintn(772);
      Exit;
    end
    else ListArchive;
    Exit;
  end;
  Close(ArchiveInput);
  lprintn(773);
  loadarc(ArchiveKind);
  Command := mci(Command);
  Command := substitute(Config.ArcPath + Common.Archive.View, '~AF', FileName);
  if Common.Archive.ViewCapture then Command := Command + ' > TGTEMP.CAP';
  shelldos(False, Config.SwapOnArchive, Command, '', '', Index);
  if Index <> 0 then
  begin
    lprintn(774);
    Exit;
  end;
  pfl(ConfigDir + '\TGTEMP1.CAP');
  kill(ConfigDir + '\TGTEMP1.CAP');
end;

{ Return the result of substitute. }
function ExpandArchiveCommand(Command: String; FileName, InputPath, OutputPath: astr): String;
begin
  Command := mci(Command);
  Command := substitute(Command, '~AF', FileName);
  Command := substitute(Command, '~AI', InputPath);
  ExpandArchiveCommand := substitute(Command, '~AP', OutputPath);
end;

{ Update Command and Passed during arcdecomp. }
procedure arcdecomp(var Passed: Boolean; Index: Integer; FileName, Pattern, Destination: astr; ReportError: Boolean);
var
  ErrorLevel: Integer;  { Error level for arcdecomp }
  Command: String;  { Command from ExpandArchiveCommand }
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

{ Update Command and Passed during arccomp. }
procedure arccomp(var Passed: Boolean; Index: Integer; FileName, Pattern: astr);
var
  Command: String;  { Command from ExpandArchiveCommand }
  ErrorLevel: Integer;  { Error level for arccomp }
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

{ Update Command and Passed during arccomment. }
procedure arccomment(var Passed: Boolean; Index: Word; FileName: astr);
var
  Command: String;  { Command from ExpandArchiveCommand }
  ErrorLevel: Integer;  { Error level for arccomment }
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

{ Update Command and Passed during arcintegritytest. }
procedure arcintegritytest(var Passed: Boolean; Index: Word; FileName: astr);
var
  Command: String;  { Command from ExpandArchiveCommand }
  ErrorLevel: Integer;  { Error level for arcintegritytest }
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

{ Update Command and Passed during virusscan. }
procedure virusscan(var Passed: Boolean; Path: astr);
var
  Command: String;  { Command from ExpandArchiveCommand }
  ErrorLevel: Integer;  { Error level for virusscan }
begin
  Command := ExpandArchiveCommand(Config.VirusScanner, Path, '', '');
  shelldos(True, Config.SwapOnArchive, Command, '',
    'Virus scanning file ' + Path + ' . . .', ErrorLevel);
  Passed := Config.PassedErrLvl = ErrorLevel;
end;

{ Update SameFormat and SavedName during conva. }
procedure conva(var Passed: Boolean; FromIndex, ToIndex: Integer; Directory, OldName, NewName: astr);
var
  InputFile: File;  { File opened using Directory }
  SavedName, DriveDir, BaseName, Extension: astr;  { Saved name, drive directory, base name and extension for conva }
  SameFormat: Boolean;  { Same format flag for conva }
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
    lprintn(775)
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
      lprintn(776);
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

{ Return Extensions after calling loadarc. }
function listarctypes: String;
var
  Extensions: String;  { Extensions for listarctypes }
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
