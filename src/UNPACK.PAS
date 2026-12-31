{ Archive extraction and progress display. }
unit Unpack;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

function unpackarc(ArchiveName, SourceDir, TargetDir: String;
                        ShowComment, ConfirmOverwrite: Boolean): Byte;

implementation

uses Dos, Crt, BBSUtil;

const
  ChunkSize = 2049;

type
  TWSHeader = packed record
    Name: String[12];  { +0x00 Name in TWSHeader }
    Stamp, Offset, Size: LongInt;  { +0x0D Stamp, offset and size in TWSHeader }
  end;

{ Return ResultCode after calling BlockRead. }
function unpackarc(ArchiveName, SourceDir, TargetDir: String;
                        ShowComment, ConfirmOverwrite: Boolean): Byte;
var
  Header: TWSHeader;  { Data read from Archive }
  Archive, Target: File;  { Binary file handle for unpackarc }
  { Retain the unused local record space in the original frame. }
  Reserved: array[1..256] of Byte;  { Reserved storage }
  I: Integer;
  SkippedFiles, SkippedBytes, FilesWritten, BytesWritten: LongInt;  { Skipped files, skipped bytes, files written and bytes written for unpackarc }
  TotalFiles, TotalBytes, NextHeader: LongInt;  { Total files, total bytes and next header for unpackarc }
  Key: Char;  { Key for unpackarc }
  NumRead, NumWritten: Word;  { Number read and number written for unpackarc }
  ResultCode: Byte;  { Result code for unpackarc }
  Buffer: array[0..ChunkSize - 1] of Char;  { Data read from Archive }
  ExtractFile: Boolean;  { Extract file flag for unpackarc }

  { Show percent. }
  procedure ShowPercent;
  begin
    if BytesWritten > 0 then
      Write(Round(BytesWritten / TotalBytes * 100):3, '%'#8#8#8#8)
    else
      Write('  0%'#8#8#8#8);
  end;

begin
  ResultCode := 0;
  BytesWritten := 0;
  FilesWritten := 0;
  SkippedFiles := 0;
  SkippedBytes := 0;
  ArchiveName := allcaps(ArchiveName);
  TargetDir := allcaps(TargetDir);
  SourceDir := allcaps(SourceDir);
  if TargetDir <> '' then
    if TargetDir[Length(TargetDir)] <> #92 then
      TargetDir := TargetDir + '\';
  if SourceDir <> '' then
    if SourceDir[Length(SourceDir)] <> #92 then
      SourceDir := SourceDir + '\';
  SourceDir := FExpand(SourceDir);
  TargetDir := FExpand(TargetDir);
  if Copy(ArchiveName, Length(ArchiveName) - 4, 4) <> '.TWS' then
    ArchiveName := ArchiveName + '.TWS';
  WriteLn;
  WriteLn('Unpacking ' + SourceDir + ArchiveName + ' to ' + TargetDir);
  Assign(Archive, SourceDir + ArchiveName);
  Reset(Archive, 1);
  if IOResult <> 0 then
    ResultCode := 1;
  {$I+}
  if ResultCode = 0 then
  begin
    BlockRead(Archive, Header, SizeOf(Header));
    if allcaps(Header.Name + '.TWS') <> allcaps(ArchiveName) then
      ResultCode := 2;
    Close(Archive);
  end;
  if ResultCode = 0 then
  begin
    Reset(Archive, 1);
    BlockRead(Archive, Header, SizeOf(Header));
    TotalBytes := Header.Size;
    TotalFiles := Header.Offset;
    if Header.Stamp > 0 then
    begin
      NextHeader := FilePos(Archive);
      BlockRead(Archive, Header, SizeOf(Header));
      if Header.Name = '**COMMENT**' then
      begin
        if ShowComment then
        begin
          WriteLn;
          Seek(Archive, Header.Offset);
          repeat
            if Header.Size > ChunkSize then
              BlockRead(Archive, Buffer, ChunkSize, NumRead)
            else
              BlockRead(Archive, Buffer, Header.Size, NumRead);
            for I := 0 to NumRead - 1 do
              Write(Buffer[I]);
            Header.Size := Header.Size - NumRead;
          until (Header.Size = 0) or (NumRead = 0) or (NumWritten <> NumRead);
          WriteLn;
          Write('Continue extraction? [No]: ');
          repeat
            Key := UpCase(ReadKey);
          until Key in [#13, 'N', 'Y'];
          if Key = 'Y' then
            WriteLn('Yes')
          else
            Write('No');
          if Key <> 'Y' then
            ResultCode := 6
          else
          begin
            Seek(Archive, NextHeader);
            BlockRead(Archive, Header, SizeOf(Header));
          end;
        end;
      end
      else
        Seek(Archive, NextHeader);
    end;
    if not ConfirmOverwrite and (ResultCode = 0) then
    begin
      Write('Extract only files which do not currently exist? [No]: ');
      repeat
        Key := UpCase(ReadKey);
      until Key in [#13, 'N', 'Y'];
      if Key = 'Y' then
        WriteLn('Yes')
      else
        WriteLn('No');
      if Key <> 'Y' then
        ConfirmOverwrite := True;
    end;
    if ResultCode = 0 then
      WriteLn;
    while ((ResultCode = 0) or (ResultCode = 4)) and (Header.Name <> '**END**') do
    begin
      NextHeader := FilePos(Archive);
      BlockRead(Archive, Header, SizeOf(Header));
      if Header.Name <> '**END**' then
      begin
        Write(#13);
        ClrEol;
        Write(mln(Header.Name, 13));
        ShowPercent;
        Assign(Target, TargetDir + Header.Name);
        {$I-}
        Reset(Target, 128);
        {$I+}
        if IOResult <> 0 then
          ExtractFile := True
        else if not ConfirmOverwrite then
        begin
          ExtractFile := False;
          Inc(SkippedFiles);
          Inc(SkippedBytes, Header.Size);
        end
        else
        begin
          Write('File exists. Overwrite? ');
          repeat
            Key := UpCase(ReadKey);
          until Key in ['N', 'Y'];
          ExtractFile := Key = 'Y';
        end;
        if not ExtractFile then
        begin
          WriteLn('Skipped');
          ResultCode := 4;
          SkippedBytes := SkippedBytes + Header.Size;
          Close(Target);
        end
        else
        begin
          {$I-}
          Rewrite(Target, 1);
          {$I+}
          if IOResult > 0 then
            ResultCode := 3;
          if (ResultCode = 0) or (ResultCode = 4) then
          begin
            Seek(Archive, Header.Offset);
            repeat
              if Header.Size > ChunkSize then
                BlockRead(Archive, Buffer, ChunkSize, NumRead)
              else
                BlockRead(Archive, Buffer, Header.Size, NumRead);
              BlockWrite(Target, Buffer, NumRead, NumWritten);
              Header.Size := Header.Size - NumRead;
              BytesWritten := NumWritten + BytesWritten;
              ShowPercent;
            until (Header.Size = 0) or (NumRead = 0) or (NumWritten <> NumRead);
            Close(Target);
            FilesWritten := FilesWritten + 1;
            WriteLn('Extracted');
            Reset(Target, 128);
            SetFTime(Target, Header.Stamp);
            Close(Target);
          end;
        end;
      end;
      Seek(Archive, NextHeader);
      BlockRead(Archive, Header, SizeOf(Header));
    end;
    Close(Archive);
  end;
  if (ResultCode = 0) or (ResultCode = 4) then
  begin
    WriteLn;
    WriteLn('Extracted: ', FilesWritten, ' files, ', BytesWritten, ' bytes');
    if ResultCode = 0 then
    begin
      if (BytesWritten + SkippedBytes <> TotalBytes) or
         (FilesWritten + SkippedFiles <> TotalFiles) then
        ResultCode := 5;
      if (ResultCode <> 0) and (ResultCode <> 3) and (ResultCode <> 4) then
        WriteLn;
    end;
  end;
  case ResultCode of
    0: WriteLn('Extraction Successful');
    1:
      begin
        WriteLn(ArchiveName + ' file not found.  Please');
        WriteLn('obtain a fresh copy of this file');
        WriteLn('from the distribution archive.');
      end;
    2:
      begin
        WriteLn(ArchiveName + ' header is corrupt.  Please');
        WriteLn('obtain a fresh copy of this file');
        WriteLn('from the distribution archive.');
      end;
    3: WriteLn(ArchiveName + ' could not be unpacked - check system for errors.');
    4: WriteLn('Some of the extracted files already existed and were skipped.');
    5:
      begin
        WriteLn('Unpacked totals do not match the');
        WriteLn('compressed totals.  The ' + ArchiveName);
        WriteLn('file has likely been modified/damaged.');
        WriteLn('Please obtain a fresh copy from the');
        WriteLn('distribution archive.');
      end;
  end;
  if (ResultCode <> 0) and (ResultCode <> 4) then
  begin
    WriteLn;
    WriteLn('Execute: "UNPACK ' + ArchiveName + ' ' + TargetDir + '".');
  end;
  unpackarc := ResultCode;
end;

end.
