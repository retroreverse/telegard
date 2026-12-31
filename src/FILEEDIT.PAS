{ File listings, searches and directory edits. }
unit FileEdit;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

const
  SortProgress: array[0..2] of Char = ('.', 'o', 'O');

procedure validatefiles;
procedure dirf(Show: Boolean);
procedure sort;
procedure uploadall;
procedure addgifspecs;
procedure adddiz;
procedure do_unlisted_download(S: astr);
procedure recalcpoints;
procedure pointdate;
procedure fbasechange(S: String);
procedure setdirs;
procedure listfiles;
procedure nf(S: String);
procedure getfileinfo;
procedure search;
procedure searchd;
procedure lfii(Show: Boolean);
procedure idl(S: String);
procedure queuefiles(QueueOnly: Boolean);
procedure newfbases;
procedure dovalidate(var Entry: FBRec; var First, Changed: Boolean);

procedure doallfiles(SkipPrompts, AllowCD: Boolean; Mask: astr);
procedure rezipstuff;
procedure convertarc(var Entry: FBRec; var Description: FileDescription;
  Extension: astr; KeepDate, Force: Boolean; var OK: Boolean);
procedure dogifspecs(var Entry: FBRec; var First, Changed: Boolean);
procedure dodiz(var Entry: FBRec; var First, Changed: Boolean);
procedure dopoints(var Entry: FBRec; var First, Changed: Boolean);
procedure dorezip(var Entry: FBRec; var First, Changed: Boolean);

function cmpfiles(A, B: FBRec): Integer;
function issorted: Boolean;
procedure sortfiles(Area: Integer);

procedure unlisted_download(Path: astr);

implementation

uses
  FILE1, Common3, DosFile, FileUtil, MailRead, ArcView, FileTag, Dos,
  TimeJunk, FileQue, CUser, Logon2;

{ List files using gfn. }
procedure listfiles;
var
  Mask: String[15];  { Mask for listfiles }
begin
  lil := 0;
  abort := False;
  Mask := '';
  gfn(Mask, LangStr($1FE));
  filescan(7, CurrentFileAreaNum, '', Mask, False, True, True, False, False);
end;

{ Update lil and abort during nf. }
procedure nf(S: String);
var
  Area, RequestedArea: Integer;  { Area and requested area for nf }
  GlobalScan: Boolean;  { Global scan from pynq }
begin
  lil := 0;
  abort := False;
  Area := CurrentFileAreaNum;
  S := allcaps(S);
  RequestedArea := value(S);
  if S <> '' then
  begin
    if S = 'G' then GlobalScan := True
    else if S = 'C' then GlobalScan := False
    else if (RequestedArea < maxulb) and ((RequestedArea >= 0) and isdigit(S[0])) then
    begin
      Area := RequestedArea;
      GlobalScan := False;
    end
    else
    begin
      lprint(LangStr(393) + 'FN' + LangStr(394));
      Exit;
    end;
  end
  else
  begin
    lprintn(511);
    GlobalScan := pynq(LangStr(512), False);
  end;
  filescan(0, Area, '', '', True, True, True, GlobalScan, False);
end;

{ Prompt for a filename mask and search the file listing. }
procedure search;
var
  Mask: String[15];  { Mask for search }
begin
  abort := False;
  lil := 0;
  Mask := '';
  gfn(Mask, LangStr($30C));
  filescan(1, CurrentFileAreaNum, '', Mask, True, True, True, True, True);
end;

{ Update abort and Query during searchd. }
procedure searchd;
var
  Query: String[21];  { Query for searchd }
  GlobalScan: Boolean;  { Global scan from pynq }
begin
  abort := False;
  lprintn(781);
  Query := '';
  input(LangStr(782), Query, 20, 1, 0);
  if Query <> '' then
  begin
    GlobalScan := pynq(LangStr(783), False);
    filescan(2, CurrentFileAreaNum, Query, '', True, True, True, GlobalScan, True);
  end;
end;

{ Update lil and abort during lfii. }
procedure lfii(Show: Boolean);
var
  Name: String[15];  { Name from align }
begin
  lil := 0;
  abort := False;
  lprintn(784);
  Name := '';
  inputset(LangStr(502), Name, 12,
    ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if Name = '' then Exit;
  Name := align(Name);
  filescan(6, CurrentFileAreaNum, '', Name, Show, False, True, True, True);
end;

{ Update UseQueue and Name during idl. }
procedure idl(S: String);
var
  Name: String[15];  { Name from allcaps }
  UseQueue: Boolean;  { Use queue from pynq }
begin
  if numbatchfiles(False) > 0 then
  begin
    UseQueue := False;
    if S = '/' then UseQueue := True
    else if S = '' then UseQueue := pynq(LangStr(653), False);
    if UseQueue then
    begin
      batchdl;
      Exit;
    end;
    nl;
  end;
  if S = '/' then
  begin
    nl;
    lprintn(951);
  end
  else
  begin
    if S = '' then
    begin
      lprintn(600);
      Name := '';
      inputset(LangStr(501), Name, 12,
        ['!', '#', '$', '%', '&', '(', ')', '*', '-', '.', '0'..'9', '?', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
    end
    else Name := allcaps(S);
    if Name <> '' then
    begin
      if Pos('.', Name) = 0 then Name := Name + '*.*';
      Name := align(Name);
      filescan(3, CurrentFileAreaNum, '', Name, True, True, True, Config.GlobalDL, True);
    end;
  end;
end;

{ Compare the supplied file entries. }
function cmpfiles(A, B: FBRec): Integer;
var
  Result: Integer;  { Result for cmpfiles }
begin
  Result := 0;
  if LangChar(794, 7) = SortKey then
    if A.Description < B.Description then Result := -1
    else if A.Description > B.Description then Result := 1;
  if LangChar(794, 5) = SortKey then
    if A.ULDate < B.ULDate then Result := -1
    else if A.ULDate > B.ULDate then Result := 1;
  if LangChar(794, 2) = SortKey then
    if A.FileDate < B.FileDate then Result := -1
    else if A.FileDate > B.FileDate then Result := 1;
  if LangChar(794, 6) = SortKey then
    if Copy(A.FileName, 10, 3) < Copy(B.FileName, 10, 3) then Result := -1
    else if Copy(A.FileName, 10, 3) > Copy(B.FileName, 10, 3) then Result := 1;
  if LangChar(794, 4) = SortKey then
    if A.FilePoints < B.FilePoints then Result := -1
    else if A.FilePoints > B.FilePoints then Result := 1;
  if LangChar(794, 1) = SortKey then
    if A.FileName < B.FileName then Result := -1
    else if A.FileName > B.FileName then Result := 1;
  if LangChar(794, 9) = SortKey then
    if A.Uploader < B.Uploader then Result := -1
    else if A.Uploader > B.Uploader then Result := 1;
  if LangChar(794, 3) = SortKey then
    if A.Size < B.Size then Result := -1
    else if A.Size > B.Size then Result := 1;
  if LangChar(794, 8) = SortKey then
    if A.Downloads < B.Downloads then Result := -1
    else if A.Downloads > B.Downloads then Result := 1;
  if ReverseSort then Result := -Result;
  cmpfiles := Result;
end;

{ Return Unsorted after calling OpenFile. }
function issorted: Boolean;
var
  I, Count: Integer;  { I and count for issorted }
  Unsorted: Boolean;  { Unsorted flag for issorted }
  A, B: FBRec;  { Working FBRec record }
begin
  Unsorted := False;
  I := 1;
  OpenFile(FileBase, 64, SizeOf(FBRec));
  Count := FileSize(FileBase);
  while (I < Count) and (not Unsorted) do
  begin
    Seek(FileBase, I - 1);
    Read(FileBase, A);
    Inc(I);
    Read(FileBase, B);
    if cmpfiles(A, B) > 0 then Unsorted := True;
  end;
  issorted := Unsorted;
  Close(FileBase);
end;

{ Update SavedArea during sortfiles. }
procedure sortfiles(Area: Integer);
var
  SavedArea, Count: LongInt;  { Saved area and count for sortfiles }
  A, B: FBRec;  { Working FBRec record }

  { Sort records. }
  procedure SortRecords(Count: Integer);
  var
    Gap, I, Left, Right: Integer;  { Gap, i, left and right for SortRecords }
  begin
    Gap := Count div 2;
    while Gap > 0 do
    begin
      sprompt(#8 + SortProgress[Gap mod 3]);
      for I := Gap + 1 to Count do
      begin
        Left := I - Gap;
        while Left > 0 do
        begin
          Right := Left + Gap;
          Seek(FileBase, Left - 1);
          Read(FileBase, A);
          Seek(FileBase, Right - 1);
          Read(FileBase, B);
          if cmpfiles(A, B) <= 0 then Left := 0
          else
          begin
            Seek(FileBase, Left - 1);
            Write(FileBase, B);
            Seek(FileBase, Right - 1);
            Write(FileBase, A);
            Left := Left - Gap;
          end;
        end;
      end;
      Gap := Gap div 2;
    end;
  end;

begin
  SavedArea := CurrentFileAreaNum;
  if Area <> CurrentFileAreaNum then changefileboard(Area);
  if Area = CurrentFileAreaNum then
  begin
    fiscan(CurrentFileAreaNum);
    lpromptn(787);
    if issorted then
    begin
      sprompt('*');
      OpenFile(FileBase, 18, SizeOf(FBRec));
      Count := FileSize(FileBase);
      SortRecords(Count);
      Close(FileBase);
      sprompt(#8);
    end;
    lprintn(16);
  end;
  loadfileboard(SavedArea);
end;

{ Update abort and Key during sort. }
procedure sort;
var
  Area: Integer;  { Area for sort }
  Key: Char;  { Key from LangChar }
  Reserved: Byte; { Original frame slot. }
  AllAreas: Boolean;  { All areas from pynq }
begin
  abort := False;
  lprintn(788);
  lprintn(789);
  lprintn(790);
  lprintn(791);
  lprintn(792);
  lprintn(793);
  nl;
  lpromptn(795);
  onek(Key, LangStr(794) + #13);
  if Key = #13 then Key := LangChar(794, 1);
  if LangChar(794, 10) <> Key then
  begin
    if (LangChar($31A, 1) = Key) or (LangChar($31A, 6) = Key) or
       (LangChar($31A, 7) = Key) or (LangChar($31A, 9) = Key) then ReverseSort := False
    else ReverseSort := True;
    SortKey := Key;
    if ReverseSort then Key := LangChar(797, 2)
    else Key := LangChar(797, 1);
    clearparams;
    setparam(1, Key);
    lpromptn(796);
    onek(Key, LangStr(797) + #13);
    if LangChar(797, 3) = Key then Exit
    else if LangChar(797, 1) = Key then ReverseSort := False
    else if LangChar(797, 2) = Key then ReverseSort := True;
    AllAreas := pynq(LangStr(798), False);
    if pynq(LangStr(799), False) then
    begin
      nl;
      if AllAreas then
      begin
        abort := False;
        Area := 0;
        while (not abort) and (Area < maxulb) and (not HangUp) do
        begin
          if fbaseac(Area) then sortfiles(Area);
          Inc(Area);
          lil := 0;
          wkey;
        end;
      end
      else sortfiles(CurrentFileAreaNum);
    end;
  end;
end;

{ Update abort and NeedHeading during uploadall. }
procedure uploadall;
var
  Area: Integer;  { Area for uploadall }
  NoChanges, NeedHeading, Automatic, IncludeCD, AllAreas: Boolean;  { No changes, need heading, automatic, include cd and all areas flag for uploadall }
  Entry: FBRec;  { Working FBRec record }
  Description: FileDescription;  { Description for uploadall }
  SavedPause: Byte;  { Saved pause for uploadall }

  { Import area and update SavedArea. }
  procedure ImportArea(Area: Integer);
  var
    ReservedStart: array[1..128] of Byte; { Original frame space. }
    Width, Height, Colors: Word;  { Width, height and colors for ImportArea }
    ReservedWord: Word; { Original frame slot. }
    SavedArea: Integer;  { Saved area for ImportArea }
    ReservedBeforeKey: array[1..4] of Byte; { Original frame space. }
    Key: Char;  { Key from LangChar }
    ImageKind: String[6];  { Image kind for ImportArea }
    Line, Name: String;  { Line and name for ImportArea }
    Search: SearchRec;  { Working SearchRec record }
    Found, Imported, LeaveArea, Allowed: Boolean;  { Found, imported, leave area and allowed flag for ImportArea }
    DosStamp: Dos.DateTime;  { DOS stamp for ImportArea }
    Converted: DateTimeRec;  { Working DateTimeRec record }
    ExistingArea: LongInt;  { Existing area from FindFileIdx }
  begin
    SavedArea := CurrentFileAreaNum;
    NoChanges := True;
    changefileboard(Area);
    if CurrentFileAreaNum = Area then
      if (not (fbcdrom in CurrentFileArea.FStatus)) or IncludeCD then
      begin
        fiscan(CurrentFileAreaNum);
        countfiles;
        OpenFile(FileBase, 66, SizeOf(FBRec));
        if NeedHeading then nl;
        statline(LangStr(504));
        NeedHeading := False;
        FindFirst(CurrentFileArea.Path + '*.*', $27, Search);
        Found := DosError = 0;
        LeaveArea := False;
        while Found and (not HangUp) do
        begin
          Name := align(Search.Name);
          ExistingArea := FindFileIdx(Name, False);
          Allowed := True;
          if ExistingArea = -1 then checktrash(Name, Allowed);
          if Allowed and ((ExistingArea < 0) or (CurrentFileAreaNum <> ExistingArea)) then
          begin
            if not NeedHeading then
            begin
              nl;
              fbaseheader(False);
              NoChanges := False;
              abort := False;
            end;
            NeedHeading := True;
            FillChar(Entry, SizeOf(FBRec), 0);
            Entry.FileName := Name;
            Entry.Size := Search.Size;
            UnpackTime(Search.Time, DosStamp);
            Move(DosStamp, Converted, SizeOf(DosStamp));
            Entry.FileDate := COMMON.dt2unix(Converted);
            Entry.FilePoints := filepoints(Entry.Size, Config.ULFPForFile);
            Entry.Uploader := caps(ThisUser.Name);
            Entry.FileStatus := [validated, available];
            Entry.ULDate := COMMON.ltime;
            Entry.DLDate := COMMON.ltime;
            Entry.Extended := -1;
            Line := '`07** `0B' + Name + ' ';
            if Entry.Size > 1000000 then
              Line := Line + mrn(cstrl(Entry.Size div 1000000) + '.' +
                cstrl(Entry.Size mod 1000000 div 10000) + 'MB', 7)
            else Line := Line + FormatNumber(Entry.Size, 7);
            Line := Line + ' `0A' + unix2ufmt(Entry.FileDate);
            Line := Line + '`70*`0B ';
            if ExistingArea <> -1 then
            begin
              sprompt(Line);
              lprintn(831);
            end
            else
              repeat
                sprompt(Line);
                if Automatic then Key := LangChar(803, 1)
                else
                begin
                  lpromptn(804);
                  onek(Key, '?' + LangStr(803) + #13);
                end;
                Allowed := True;
                if Key = '?' then
                begin
                  lprintn(800);
                  lprintn(801);
                  lprintn(802);
                  Allowed := False;
                end
                else if LangChar(803, 1) = Key then
                begin
                  loadfdesc(Entry, Description);
                  Imported := False;
                  if arctype(Copy(Entry.FileName, 10, 3)) > 0 then
                  begin
                    lpromptn(691);
                    getdiz(CurrentFileArea.Path, Entry, Description, False, Imported);
                  end
                  else if Automatic then lprintn(833);
                  if not Imported then
                    if Automatic then Entry.Description := LangStr(833)
                    else fileinfo(Entry, Description, True);
                  if isgifext(Entry.FileName) then
                    if fbusegifspecs in CurrentFileArea.FStatus then
                    begin
                      getgifspecs(sqoutsp(CurrentFileArea.Path + Entry.FileName),
                        Width, Height, Colors, ImageKind);
                      Line := cstrl(Width) + 'x' + cstrl(Height) + ',' +
                        cstrl(Colors) + 'c,' + ImageKind;
                      if ImageKind <> 'NOTGIF' then
                      begin
                        addgifdesc(Line, Entry, Description);
                        sprint('GifSpec=' + Line);
                        nl;
                      end;
                    end;
                  savefdesc(Entry, Description);
                  Seek(FileBase, FileSize(FileBase));
                  Write(FileBase, Entry);
                  AddFileIdx(Entry.FileName, CurrentFileAreaNum);
                  sl1('Uploaded "' + sqoutsp(Name) + '" to `0E' + CurrentFileArea.Desc + '`07');
                end
                else if LangChar(803, 2) = Key then
                begin
                  setparam(1, sqoutsp(Search.Name));
                  if pynq(LangStr(805), False) then kill(CurrentFileArea.Path + Search.Name)
                  else Allowed := False;
                end
                else if LangChar(803, 3) = Key then
                begin
                  if pynq(LangStr(806), False) then
                  begin
                    LeaveArea := True;
                    Close(FileBase);
                    loadfileboard(SavedArea);
                    Exit;
                  end
                  else Allowed := False;
                end
                else if LangChar(803, 4) = Key then
                begin
                  abort := True;
                  Close(FileBase);
                  loadfileboard(SavedArea);
                  Exit;
                end;
              until Allowed or HangUp;
          end;
          FindNext(Search);
          Found := DosError = 0;
        end;
        Close(FileBase);
      end;
    loadfileboard(SavedArea);
  end;

begin
  lprintn(807);
  abort := False;
  NeedHeading := True;
  SavedPause := pausemode;
  pausemode := 0;
  IncludeCD := False;
  AllAreas := pynq(LangStr(808), False);
  if AllAreas then IncludeCD := pynq(LangStr(809), False);
  Automatic := pynq(LangStr(832), False);
  statline('');
  if AllAreas then
  begin
    Area := 0;
    while (not abort) and (Area < maxulb) and (not HangUp) do
    begin
      if fbaseac(Area) then ImportArea(Area);
      Inc(Area);
      wkey;
    end;
  end
  else ImportArea(CurrentFileAreaNum);
  if NoChanges then
  begin
    nl;
    nl;
  end;
  pausemode := SavedPause;
end;

{ Update lil and SavedDate during pointdate. }
procedure pointdate;
var
  SavedDate: LongInt;  { Saved date for pointdate }
begin
  lil := 0;
  SavedDate := newdate;
  inputdatetime(LangStr(811), newdate, True, False);
  if SavedDate <> newdate then lprintn(812);
end;

{ Update lil during dirf. }
procedure dirf(Show: Boolean);
var
  Mask: String;  { Mask for dirf }
begin
  lil := 0;
  gfn(Mask, aonoff(Show, LangStr($32D), LangStr($32E)));
  nl;
  dosdir(CurrentFileArea.Path, Mask, Show);
end;

{ Update Area and Reply during fbasechange. }
procedure fbasechange(S: String);
var
  Reply: String[3];  { Reply for fbasechange }
  Area: Integer;  { Area from value }
  Done: Boolean;  { Signals completion of the loop }
begin
  if S <> '' then
  begin
    if isdigit(S[1]) then
    begin
      Area := value(S);
      if Area < maxulb then
      begin
        changefileboard(Area);
        if Pos(';', S) > 0 then
        begin
          Reply := Copy(S, Pos(';', S) + 1, 255);
          MenuOverridePath := Config.MenuPath + Reply + '.MNU';
          MenuOverride := True;
        end;
        MsgAreaChanged := True;
      end;
    end;
    case S[1] of
      '+': begin
             Area := CurrentFileAreaNum;
             if Area >= maxulb then Area := 0
             else
               repeat
                 Inc(Area);
                 changefileboard(Area);
               until (CurrentFileAreaNum = Area) or (Area > maxulb);
             if CurrentFileAreaNum <> Area then
             begin
               lprintn(547);
               changefileboard(CurrentFileAreaNum);
             end
             else MsgAreaChanged := True;
           end;
      '-': begin
             Area := CurrentFileAreaNum;
             if CurrentFileAreaNum <= 0 then Area := maxulb
             else
               repeat
                 Dec(Area);
                 changefileboard(Area);
               until (CurrentFileAreaNum = Area) or (Area <= 0);
             if CurrentFileAreaNum <> Area then
             begin
               lprintn(548);
               changefileboard(CurrentFileAreaNum);
             end
             else MsgAreaChanged := True;
           end;
      'L': fbaselist(False);
    end;
  end
  else
  begin
    if novice in ThisUser.Flags then fbaselist(False);
    nl;
    Done := False;
    while (not Done) and (not HangUp) do
    begin
      Reply := '';
      inputmain(LangStr(549), Reply, ['0'..'9', '?', LangChar(550, 1)], 0, 5, 1, 0);
      if (Reply = '') or (Reply = LangChar($226, 1)) then Done := True
      else if Reply = '?' then
      begin
        fbaselist(False);
        nl;
      end
      else if Reply <> '' then
      begin
        Area := cfbase(False, value(Reply));
        if (Area >= 0) and (Area < maxulb) then
        begin
          changefileboard(Area);
          Done := True;
        end;
      end;
    end;
    MsgAreaChanged := True;
  end;
end;

{ Set dirs and update SavedArea. }
procedure setdirs;
var
  Reply: String[70];  { Reply from trim }
  Token: String[11];  { Token for setdirs }
  Mode: Byte;  { Mode for setdirs }
  Area, First, Last, Index, SavedArea: Integer;  { Area, first, last, index and saved area for setdirs }
  Done: Boolean;  { Signals completion of the loop }
begin
  SavedArea := CurrentFileAreaNum;
  if novice in ThisUser.Flags then
  begin
    fbaselist(True);
    nl;
  end
  else nl;
  Done := False;
  while (not Done) and (not HangUp) do
  begin
    Reply := '';
    inputmain(LangStr(551), Reply, [' ', '+', '-', '0'..'9', '?', LangChar(552, 1)], 0, 70, 1, 0);
    Reply := trim(Reply);
    if (Reply = '') or (Reply = LangChar($228, 1)) then Done := True
    else if Reply = '?' then
    begin
      fbaselist(True);
      nl;
    end
    else if Reply <> '' then
    begin
      nl;
      while Length(Reply) > 0 do
      begin
        Reply := ltrim(Reply);
        if Pos(' ', Reply) > 0 then
        begin
          Token := Copy(Reply, 1, Pos(' ', Reply) - 1);
          Delete(Reply, 1, Pos(' ', Reply));
          Reply := ltrim(Reply);
        end
        else
        begin
          Token := Reply;
          Reply := '';
        end;
        Mode := 0;
        if (Token[1] = '+') or (Token[1] = '-') then
        begin
          if Token[1] = '+' then Mode := 1;
          if Token[1] = '-' then Mode := 2;
          Delete(Token, 1, 1);
        end;
        if Pos('-', Token) > 0 then
        begin
          First := value(Copy(Token, 1, Pos('-', Token) - 1));
          Last := value(Copy(Token, Pos('-', Token) + 1, Length(Token)));
        end
        else
        begin
          First := value(Token);
          Last := value(Token);
        end;
        if First <= Last then
          if (First >= 0) and (Last < maxulb) then
            for Index := First to Last do
            begin
              Area := cfbase(False, Index);
              fiscan(Area);
              if fbaseac(Area) then
                if (Area >= 0) and (Area < maxulb) then
                  if CurrentFileArea.ScanType = 2 then
                  begin
                    CurrentFileScan.FileScan := True;
                    lprintn(553);
                  end
                  else
                  begin
                    case Mode of
                      0: CurrentFileScan.FileScan := not CurrentFileScan.FileScan;
                      1: CurrentFileScan.FileScan := True;
                      2: CurrentFileScan.FileScan := False;
                    end;
                    if CurrentFileScan.FileScan then lprintn(554)
                    else lprintn(555);
                    savefscan;
                  end;
            end;
      end;
      nl;
    end;
  end;
  MsgAreaChanged := True;
  loadfileboard(SavedArea);
end;

{ Update Path and Name during unlisted_download. }
procedure unlisted_download(Path: astr);
var
  CDROM: Boolean;  { Cdrom from disktype }
  Name: astr;  { Name from stripname }
  F: File;  { File opened using Path }
  Size: LongInt;  { Size from FileSize }
  Finished: Boolean;  { Finished flag for unlisted_download }
  Key: Char;  { Key for unlisted_download }
begin
  if Path <> '' then
    if not exist(Path) then lprintn($33E)
    else if (Pos('?', Path) > 0) or (Pos('*', Path) > 0) then lprintn($33A)
    else
    begin
      Path := FExpand(Path);
      Name := stripname(Path);
      Path := Copy(Path, 1, Length(Path) - Length(Name));
      Assign(F, Path + Name);
      OpenFile(F, 64, 1);
      if IOResult = 0 then
      begin
        Size := FileSize(F);
        Close(F);
      end;
      CDROM := disktype(Path) = 3;
      repeat
        Finished := True;
        lprintn(827);
        lprint(LangStr(650) + Name);
        lprint(LangStr(713) + FormatNumber(Size, 0) + ' ' +
          aonoff(Size = 1, LangStr(86), LangStr(87)));
        lpromptn(828);
        onek(Key, LangStr(829) + #13);
        if (Key = #13) or (LangChar($33D, 1) = Key) then
          send1(Path, Name, Size, Config.UnlistFP, False, CDROM, ThisUser.DefProtocol, Finished)
        else if LangChar(829, 2) = Key then
        begin
          cstuff(25, 2, False, ThisUser, CurrentUserNum);
          Finished := False;
        end;
        nl;
      until Finished or HangUp;
    end;
end;

{ Call inputset and unlisted_download from do_unlisted_download. }
procedure do_unlisted_download(S: astr);
begin
  if S = '' then
    inputset(LangStr(825), S, 70,
      ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', ':', '@', 'A'..'Z', '\', '^', '_', '{', '}', '~']);
  unlisted_download(S);
end;

{ Update abort and Name during queuefiles. }
procedure queuefiles(QueueOnly: Boolean);
var
  Name: String[15];  { Name from align }
begin
  abort := False;
  lprintn(824);
  Name := '';
  inputset(LangStr(501), Name, 12,
    ['!', '#', '$', '%', '&', '(', ')', '*', '-', '.', '0'..'9', '?', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if Name = '' then Exit;
  Name := align(Name);
  filescan(4, CurrentFileAreaNum, '', Name, True, True, True, Config.GlobalDL, True);
end;

{ Retrieve fileinfo using lprintn. }
procedure getfileinfo;
var
  Name: String[15];  { Name from align }
begin
  lil := 0;
  abort := False;
  Name := '';
  lprintn(822);
  inputset(LangStr(502), Name, 12,
    ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if Name = '' then Exit;
  Name := align(Name);
  filescan(8, CurrentFileAreaNum, '', Name, True, False, True, True, True);
end;

{ Update abort and Mask during doallfiles. }
procedure doallfiles(SkipPrompts, AllowCD: Boolean; Mask: astr);
var
  Area: Integer;  { Area for doallfiles }
  AllAreas, IncludeCD: Boolean;  { All areas and include cd flag for doallfiles }
  Entry: FBRec;  { Working FBRec record }
  ChangedHere, ChangedTotal: Integer;  { Changed here and changed total for doallfiles }

  { Process area and update SavedArea. }
  procedure ProcessArea(Area: Integer);
  var
    SavedArea, Position: LongInt;  { Saved area and position for ProcessArea }
    Changed, First: Boolean;  { Changed and first flag for ProcessArea }
  begin
    SavedArea := CurrentFileAreaNum;
    changefileboard(Area);
    First := True;
    if CurrentFileAreaNum = Area then
      if (not (fbcdrom in CurrentFileArea.FStatus)) or IncludeCD then
      begin
        if ChangedHere > 0 then nl;
        ChangedHere := 0;
        statline(LangStr(504));
        fiscan(CurrentFileAreaNum);
        OpenFile(FileBase, 66, SizeOf(FBRec));
        for Position := 0 to FileSize(FileBase) - 1 do
        begin
          if abort or HangUp then Break;
          Seek(FileBase, Position);
          Read(FileBase, Entry);
          Changed := False;
          if (Mask = '') or fit(Entry.FileName, Mask) then
            FileEditAction(Entry, First, Changed);
          if Changed then
          begin
            Seek(FileBase, Position);
            Write(FileBase, Entry);
            Inc(ChangedTotal);
            Inc(ChangedHere);
          end;
          wkey;
        end;
        Close(FileBase);
      end;
    loadfileboard(SavedArea);
  end;

begin
  abort := False;
  if Mask <> '' then Mask := align(Mask);
  IncludeCD := False;
  if SkipPrompts then AllAreas := True
  else
  begin
    AllAreas := pynq(LangStr(808), False);
    if AllAreas and AllowCD then IncludeCD := pynq(LangStr($329), False);
  end;
  lil := 0;
  ChangedTotal := 0;
  ChangedHere := 0;
  if not SkipPrompts then SkipPrompts := pynq(LangStr($32A), True);
  if SkipPrompts then
  begin
    nl;
    if AllAreas then
    begin
      Area := 0;
      while (not abort) and (Area < maxulb) and (not HangUp) do
      begin
        ProcessArea(Area);
        Inc(Area);
        wkey;
      end;
    end
    else ProcessArea(CurrentFileAreaNum);
    if ChangedHere = 0 then nl;
    setparam(1, cstrl(ChangedTotal));
    if ChangedTotal > 0 then lprintn(820)
    else lprintn(821);
  end
  else nl;
end;

{ Update lil and Spec during dogifspecs. }
procedure dogifspecs(var Entry: FBRec; var First, Changed: Boolean);
var
  Width, Height, Colors: Word;  { Width, height and colors for dogifspecs }
  Kind: String[7];  { Kind for dogifspecs }
  Spec: String;  { Spec from cstrl }
  Description: FileDescription;  { Description for dogifspecs }
begin
  lil := 0;
  setparam(1, Entry.FileName);
  if isgifext(Entry.FileName) and exist(CurrentFileArea.Path + Entry.FileName) then
  begin
    getgifspecs(sqoutsp(CurrentFileArea.Path + Entry.FileName), Width, Height, Colors, Kind);
    Spec := cstrl(Width) + 'x' + cstrl(Height) + ',' + cstrl(Colors) + 'c,' + Kind;
    if First then
    begin
      nl;
      nl;
      First := False;
    end;
    if Kind = 'NOTGIF' then lprintn(816)
    else
    begin
      loadfdesc(Entry, Description);
      addgifdesc(Spec, Entry, Description);
      sprint('`0E' + Entry.FileName + '`07  GifSpec=' + Spec);
      savefdesc(Entry, Description);
      Changed := True;
    end;
  end;
end;

{ Update lil and Kind during dodiz. }
procedure dodiz(var Entry: FBRec; var First, Changed: Boolean);
var
  Kind: Integer;  { Kind from arctype }
  Imported: Boolean;  { Imported flag for dodiz }
  Description: FileDescription;  { Description for dodiz }
begin
  lil := 0;
  setparam(1, Entry.FileName);
  if exist(CurrentFileArea.Path + sqoutsp(Entry.FileName)) then
  begin
    Kind := arctype(Copy(Entry.FileName, 10, 3));
    if Kind > 0 then
    begin
      loadfdesc(Entry, Description);
      if First then
      begin
        nl;
        nl;
        First := False;
      end;
      sprompt('`0E' + Entry.FileName + '  `0B');
      getdiz(CurrentFileArea.Path, Entry, Description, Boolean(Kind), Imported);
      if Imported then
      begin
        savefdesc(Entry, Description);
        Changed := True;
      end;
    end;
  end;
end;

{ Update lil and Points during dopoints. }
procedure dopoints(var Entry: FBRec; var First, Changed: Boolean);
var
  Points: Integer;  { Points from filepoints }
begin
  lil := 0;
  setparam(1, Entry.FileName);
  Points := filepoints(Entry.Size, Config.ULFPForFile);
  if Points <> Entry.FilePoints then
  begin
    if First then
    begin
      nl;
      nl;
      First := False;
    end;
    sprint('`0E' + Entry.FileName + '  `0B' + cstrl(Points) + ' ' +
      aonoff(Points = 1, LangStr(88), LangStr(89)));
    Entry.FilePoints := Points;
    Changed := True;
  end;
end;

{ Update lil and Changed during dovalidate. }
procedure dovalidate(var Entry: FBRec; var First, Changed: Boolean);
var
  Stamp: LongInt;  { Stamp from COMMON.dt2unix }
  DosStamp: Dos.DateTime;  { DOS stamp for dovalidate }
  Converted: DateTimeRec;  { Working DateTimeRec record }
  F: File;  { File opened using sqoutsp }
begin
  lil := 0;
  if exist(CurrentFileArea.Path + sqoutsp(Entry.FileName)) then
  begin
    if offline in Entry.FileStatus then Changed := True;
    Exclude(Entry.FileStatus, offline);
    Assign(F, sqoutsp(CurrentFileArea.Path + Entry.FileName));
    OpenFile(F, 64, 1);
    if IOResult = 0 then
    begin
      GetFTime(F, Stamp);
      UnpackTime(Stamp, DosStamp);
      Move(DosStamp, Converted, SizeOf(DosStamp));
      Stamp := COMMON.dt2unix(Converted);
      if Stamp <> Entry.FileDate then
      begin
        Entry.FileDate := Stamp;
        Changed := True;
      end;
      Stamp := FileSize(F);
      if Stamp <> Entry.Size then
      begin
        Entry.Size := Stamp;
        Changed := True;
      end;
      Close(F);
    end;
  end
  else if not (offline in Entry.FileStatus) then
  begin
    Include(Entry.FileStatus, offline);
    Changed := True;
  end;
  if Changed then
  begin
    if First then
    begin
      nl;
      nl;
      First := False;
    end;
    if offline in Entry.FileStatus then
      sprint('`0E' + Entry.FileName + '  `0B' + LangStr(575))
    else
      sprint('`0E' + Entry.FileName + '  `0B' + FormatTimeStamp('%m/%d/%Y', Entry.FileDate) +
        ', ' + cstrl(Entry.Size) + ' ' + aonoff(Entry.Size = 1, LangStr(86), LangStr(87)));
  end;
end;

{ Update lil and Kind during dorezip. }
procedure dorezip(var Entry: FBRec; var First, Changed: Boolean);
var
  Kind: Byte;  { Kind from arctype }
  Reserved: Byte; { Original frame slot. }
  Description: FileDescription;  { Description for dorezip }
begin
  lil := 0;
  Kind := arctype(Copy(Entry.FileName, 10, 3));
  if (Kind <> 0) and exist(CurrentFileArea.Path + sqoutsp(Entry.FileName)) then
  begin
    if First then
    begin
      nl;
      nl;
      First := False;
    end;
    if (Kind <> TargetArchive) or ArchiveOption then
      sprompt('`0E' + Entry.FileName + '  ');
    loadfdesc(Entry, Description);
    convertarc(Entry, Description, TargetExtension, False, ArchiveOption, Changed);
    if Changed then savefdesc(Entry, Description);
  end;
end;

{ Add gifspecs and update FileEditAction. }
procedure addgifspecs;
begin
  lprintn(817);
  FileEditAction := dogifspecs;
  doallfiles(False, True, '');
end;

{ Add diz and update FileEditAction. }
procedure adddiz;
begin
  lprintn(819);
  FileEditAction := dodiz;
  doallfiles(False, True, '');
end;

{ Update FileEditAction during recalcpoints. }
procedure recalcpoints;
begin
  lprintn(818);
  FileEditAction := dopoints;
  doallfiles(False, True, '');
end;

{ Update FileEditAction during validatefiles. }
procedure validatefiles;
begin
  lprintn(815);
  FileEditAction := dovalidate;
  doallfiles(False, True, '');
end;

{ Update FileEditAction and Extensions during rezipstuff. }
procedure rezipstuff;
var
  Mask, Extensions: astr;  { Mask and extensions for rezipstuff }
begin
  FileEditAction := dorezip;
  gfn(Mask, LangStr($398));
  Extensions := listarctypes;
  if Extensions = '' then lprintn(1590)
  else
  begin
    lpromptn(1591);
    sprint(Extensions);
    nl;
    TargetExtension := '';
    inputset(LangStr(1593), TargetExtension, 3,
      ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
    if arctype(TargetExtension) = 0 then lprintn(1594)
    else if TargetExtension <> '' then
    begin
      TargetArchive := arctype(TargetExtension);
      ArchiveOption := pynq(LangStr(921), False);
      doallfiles(False, False, Mask);
    end;
  end;
end;

{ Update SavedArea and SavedScan during newfbases. }
procedure newfbases;
var
  Area, SavedArea: Integer;  { Area and saved area for newfbases }
  SavedScan: Boolean;  { Saved scan flag for newfbases }
  Count: Integer;  { Count for newfbases }
begin
  SavedArea := CurrentFileAreaNum;
  SavedScan := ScanAreaLoad;
  ScanAreaLoad := True;
  Count := 0;
  for Area := 1 to maxulb do
  begin
    loadfileboard(Area);
    if (CurrentFileAreaNum = Area) and (CurrentFileArea.CreateDate >= ThisUser.LastDate) then
      if aacs(CurrentFileArea.ListACS) then
      begin
        if Count = 0 then lprintn(745);
        lprintn(746);
        Inc(Count);
      end;
  end;
  if Count = 0 then lprintn(747);
  ScanAreaLoad := SavedScan;
  loadfileboard(SavedArea);
end;

{ Convert arc and update OldName. }
procedure convertarc(var Entry: FBRec; var Description: FileDescription;
  Extension: astr; KeepDate, Force: Boolean; var OK: Boolean);
var
  OldName, NewName: astr;  { Old name and new name for convertarc }
  FromKind, ToKind: Byte;  { From kind and to kind for convertarc }
  F: File;  { File opened using CurrentFileArea.Path }
begin
  OK := False;
  OldName := sqoutsp(Entry.FileName);
  FromKind := arctype(Copy(Entry.FileName, 10, 3));
  loadarc(FromKind);
  ToKind := arctype(Extension);
  if FromKind <> 0 then
  begin
    if ((FromKind <> ToKind) or Force) and (ToKind > 0) then
    begin
      loadarc(ToKind);
      NewName := sqoutsp(Copy(Entry.FileName, 1, 9) + Common.Archive.Extension);
      setparam(2, Common.Archive.Extension);
      lpromptn(687);
      OK := True;
      conva(OK, FromKind, ToKind, CurrentFileArea.Path, OldName, NewName);
      if OK then
      begin
        Assign(F, CurrentFileArea.Path + NewName);
        OpenFile(F, 66, 1);
        if IOResult = 0 then
        begin
          {$I+}
          Entry.Size := FileSize(F);
          Entry.FileName := align(NewName);
          setparam(1, Entry.FileName);
          Close(F);
          if OldName <> NewName then
          begin
            Assign(F, CurrentFileArea.Path + OldName);
            Rewrite(F);
            Close(F);
            Erase(F);
          end;
          {$I-}
          lprintn(689);
          initdesc(Entry, Description);
          OK := True;
        end
        else OK := False;
      end
      else
      begin
        lprintn(690);
        kill(CurrentFileArea.Path + NewName);
        syslog('Failed to convert "' + Entry.FileName + '" to ' + Common.Archive.Extension + ' format!');
      end;
    end;
  end
  else if KeepDate then begin end;
end;

end.
