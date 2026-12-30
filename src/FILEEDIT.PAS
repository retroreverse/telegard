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

procedure listfiles;
var
  Mask: String[15];
begin
  lil := 0;
  abort := False;
  Mask := '';
  gfn(Mask, LangStr($1FE));
  filescan(7, CurrentFileAreaNum, '', Mask, False, True, True, False, False);
end;

procedure nf(S: String);
var
  Area, RequestedArea: Integer;
  GlobalScan: Boolean;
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
      lprint(LangStr($189) + 'FN' + LangStr($18A));
      Exit;
    end;
  end
  else
  begin
    lprintn($1FF);
    GlobalScan := pynq(LangStr($200), False);
  end;
  filescan(0, Area, '', '', True, True, True, GlobalScan, False);
end;

procedure search;
var
  Mask: String[15];
begin
  abort := False;
  lil := 0;
  Mask := '';
  gfn(Mask, LangStr($30C));
  filescan(1, CurrentFileAreaNum, '', Mask, True, True, True, True, True);
end;

procedure searchd;
var
  Query: String[21];
  GlobalScan: Boolean;
begin
  abort := False;
  lprintn($30D);
  Query := '';
  input(LangStr($30E), Query, 20, 1, 0);
  if Query <> '' then
  begin
    GlobalScan := pynq(LangStr($30F), False);
    filescan(2, CurrentFileAreaNum, Query, '', True, True, True, GlobalScan, True);
  end;
end;

procedure lfii(Show: Boolean);
var
  Name: String[15];
begin
  lil := 0;
  abort := False;
  lprintn($310);
  Name := '';
  inputset(LangStr($1F6), Name, 12,
    ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if Name = '' then Exit;
  Name := align(Name);
  filescan(6, CurrentFileAreaNum, '', Name, Show, False, True, True, True);
end;

procedure idl(S: String);
var
  Name: String[15];
  UseQueue: Boolean;
begin
  if numbatchfiles(False) > 0 then
  begin
    UseQueue := False;
    if S = '/' then UseQueue := True
    else if S = '' then UseQueue := pynq(LangStr($28D), False);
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
    lprintn($3B7);
  end
  else
  begin
    if S = '' then
    begin
      lprintn($258);
      Name := '';
      inputset(LangStr($1F5), Name, 12,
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

function cmpfiles(A, B: FBRec): Integer;
var
  Result: Integer;
begin
  Result := 0;
  if LangChar($31A, 7) = SortKey then
    if A.Description < B.Description then Result := -1
    else if A.Description > B.Description then Result := 1;
  if LangChar($31A, 5) = SortKey then
    if A.ULDate < B.ULDate then Result := -1
    else if A.ULDate > B.ULDate then Result := 1;
  if LangChar($31A, 2) = SortKey then
    if A.FileDate < B.FileDate then Result := -1
    else if A.FileDate > B.FileDate then Result := 1;
  if LangChar($31A, 6) = SortKey then
    if Copy(A.FileName, 10, 3) < Copy(B.FileName, 10, 3) then Result := -1
    else if Copy(A.FileName, 10, 3) > Copy(B.FileName, 10, 3) then Result := 1;
  if LangChar($31A, 4) = SortKey then
    if A.FilePoints < B.FilePoints then Result := -1
    else if A.FilePoints > B.FilePoints then Result := 1;
  if LangChar($31A, 1) = SortKey then
    if A.FileName < B.FileName then Result := -1
    else if A.FileName > B.FileName then Result := 1;
  if LangChar($31A, 9) = SortKey then
    if A.Uploader < B.Uploader then Result := -1
    else if A.Uploader > B.Uploader then Result := 1;
  if LangChar($31A, 3) = SortKey then
    if A.Size < B.Size then Result := -1
    else if A.Size > B.Size then Result := 1;
  if LangChar($31A, 8) = SortKey then
    if A.Downloads < B.Downloads then Result := -1
    else if A.Downloads > B.Downloads then Result := 1;
  if ReverseSort then Result := -Result;
  cmpfiles := Result;
end;

function issorted: Boolean;
var
  I, Count: Integer;
  Unsorted: Boolean;
  A, B: FBRec;
begin
  Unsorted := False;
  I := 1;
  OpenFile(FileBase, $40, SizeOf(FBRec));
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

procedure sortfiles(Area: Integer);
var
  SavedArea, Count: LongInt;
  A, B: FBRec;

  procedure SortRecords(Count: Integer);
  var
    Gap, I, Left, Right: Integer;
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
    lpromptn($313);
    if issorted then
    begin
      sprompt('*');
      OpenFile(FileBase, $12, SizeOf(FBRec));
      Count := FileSize(FileBase);
      SortRecords(Count);
      Close(FileBase);
      sprompt(#8);
    end;
    lprintn($10);
  end;
  loadfileboard(SavedArea);
end;

procedure sort;
var
  Area: Integer;
  Key: Char;
  Reserved: Byte; { Original frame slot. }
  AllAreas: Boolean;
begin
  abort := False;
  lprintn($314);
  lprintn($315);
  lprintn($316);
  lprintn($317);
  lprintn($318);
  lprintn($319);
  nl;
  lpromptn($31B);
  onek(Key, LangStr($31A) + #13);
  if Key = #13 then Key := LangChar($31A, 1);
  if LangChar($31A, 10) <> Key then
  begin
    if (LangChar($31A, 1) = Key) or (LangChar($31A, 6) = Key) or
       (LangChar($31A, 7) = Key) or (LangChar($31A, 9) = Key) then ReverseSort := False
    else ReverseSort := True;
    SortKey := Key;
    if ReverseSort then Key := LangChar($31D, 2)
    else Key := LangChar($31D, 1);
    clearparams;
    setparam(1, Key);
    lpromptn($31C);
    onek(Key, LangStr($31D) + #13);
    if LangChar($31D, 3) = Key then Exit
    else if LangChar($31D, 1) = Key then ReverseSort := False
    else if LangChar($31D, 2) = Key then ReverseSort := True;
    AllAreas := pynq(LangStr($31E), False);
    if pynq(LangStr($31F), False) then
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

procedure uploadall;
var
  Area: Integer;
  NoChanges, NeedHeading, Automatic, IncludeCD, AllAreas: Boolean;
  Entry: FBRec;
  Description: FileDescription;
  SavedPause: Byte;

  procedure ImportArea(Area: Integer);
  var
    ReservedStart: array[1..128] of Byte; { Original frame space. }
    Width, Height, Colors: Word;
    ReservedWord: Word; { Original frame slot. }
    SavedArea: Integer;
    ReservedBeforeKey: array[1..4] of Byte; { Original frame space. }
    Key: Char;
    ImageKind: String[6];
    Line, Name: String;
    Search: SearchRec;
    Found, Imported, LeaveArea, Allowed: Boolean;
    DosStamp: Dos.DateTime;
    Converted: DateTimeRec;
    ExistingArea: LongInt;
  begin
    SavedArea := CurrentFileAreaNum;
    NoChanges := True;
    changefileboard(Area);
    if CurrentFileAreaNum = Area then
      if (not (fbcdrom in CurrentFileArea.FStatus)) or IncludeCD then
      begin
        fiscan(CurrentFileAreaNum);
        countfiles;
        OpenFile(FileBase, $42, SizeOf(FBRec));
        if NeedHeading then nl;
        statline(LangStr($1F8));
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
              lprintn($33F);
            end
            else
              repeat
                sprompt(Line);
                if Automatic then Key := LangChar($323, 1)
                else
                begin
                  lpromptn($324);
                  onek(Key, '?' + LangStr($323) + #13);
                end;
                Allowed := True;
                if Key = '?' then
                begin
                  lprintn($320);
                  lprintn($321);
                  lprintn($322);
                  Allowed := False;
                end
                else if LangChar($323, 1) = Key then
                begin
                  loadfdesc(Entry, Description);
                  Imported := False;
                  if arctype(Copy(Entry.FileName, 10, 3)) > 0 then
                  begin
                    lpromptn($2B3);
                    getdiz(CurrentFileArea.Path, Entry, Description, False, Imported);
                  end
                  else if Automatic then lprintn($341);
                  if not Imported then
                    if Automatic then Entry.Description := LangStr($341)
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
                else if LangChar($323, 2) = Key then
                begin
                  setparam(1, sqoutsp(Search.Name));
                  if pynq(LangStr($325), False) then kill(CurrentFileArea.Path + Search.Name)
                  else Allowed := False;
                end
                else if LangChar($323, 3) = Key then
                begin
                  if pynq(LangStr($326), False) then
                  begin
                    LeaveArea := True;
                    Close(FileBase);
                    loadfileboard(SavedArea);
                    Exit;
                  end
                  else Allowed := False;
                end
                else if LangChar($323, 4) = Key then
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
  lprintn($327);
  abort := False;
  NeedHeading := True;
  SavedPause := pausemode;
  pausemode := 0;
  IncludeCD := False;
  AllAreas := pynq(LangStr($328), False);
  if AllAreas then IncludeCD := pynq(LangStr($329), False);
  Automatic := pynq(LangStr($340), False);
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

procedure pointdate;
var
  SavedDate: LongInt;
begin
  lil := 0;
  SavedDate := newdate;
  inputdatetime(LangStr($32B), newdate, True, False);
  if SavedDate <> newdate then lprintn($32C);
end;

procedure dirf(Show: Boolean);
var
  Mask: String;
begin
  lil := 0;
  gfn(Mask, aonoff(Show, LangStr($32D), LangStr($32E)));
  nl;
  dosdir(CurrentFileArea.Path, Mask, Show);
end;

procedure fbasechange(S: String);
var
  Reply: String[3];
  Area: Integer;
  Done: Boolean;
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
               lprintn($223);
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
               lprintn($224);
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
      inputmain(LangStr($225), Reply, ['0'..'9', '?', LangChar($226, 1)], 0, 5, 1, 0);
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

procedure setdirs;
var
  Reply: String[70];
  Token: String[11];
  Mode: Byte;
  Area, First, Last, Index, SavedArea: Integer;
  Done: Boolean;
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
    inputmain(LangStr($227), Reply, [' ', '+', '-', '0'..'9', '?', LangChar($228, 1)], 0, 70, 1, 0);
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
                    lprintn($229);
                  end
                  else
                  begin
                    case Mode of
                      0: CurrentFileScan.FileScan := not CurrentFileScan.FileScan;
                      1: CurrentFileScan.FileScan := True;
                      2: CurrentFileScan.FileScan := False;
                    end;
                    if CurrentFileScan.FileScan then lprintn($22A)
                    else lprintn($22B);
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

procedure unlisted_download(Path: astr);
var
  CDROM: Boolean;
  Name: astr;
  F: File;
  Size: LongInt;
  Finished: Boolean;
  Key: Char;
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
      OpenFile(F, $40, 1);
      if IOResult = 0 then
      begin
        Size := FileSize(F);
        Close(F);
      end;
      CDROM := disktype(Path) = 3;
      repeat
        Finished := True;
        lprintn($33B);
        lprint(LangStr($28A) + Name);
        lprint(LangStr($2C9) + FormatNumber(Size, 0) + ' ' +
          aonoff(Size = 1, LangStr($56), LangStr($57)));
        lpromptn($33C);
        onek(Key, LangStr($33D) + #13);
        if (Key = #13) or (LangChar($33D, 1) = Key) then
          send1(Path, Name, Size, Config.UnlistFP, False, CDROM, ThisUser.DefProtocol, Finished)
        else if LangChar($33D, 2) = Key then
        begin
          cstuff(25, 2, False, ThisUser, CurrentUserNum);
          Finished := False;
        end;
        nl;
      until Finished or HangUp;
    end;
end;

procedure do_unlisted_download(S: astr);
begin
  if S = '' then
    inputset(LangStr($339), S, 70,
      ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', ':', '@', 'A'..'Z', '\', '^', '_', '{', '}', '~']);
  unlisted_download(S);
end;

procedure queuefiles(QueueOnly: Boolean);
var
  Name: String[15];
begin
  abort := False;
  lprintn($338);
  Name := '';
  inputset(LangStr($1F5), Name, 12,
    ['!', '#', '$', '%', '&', '(', ')', '*', '-', '.', '0'..'9', '?', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if Name = '' then Exit;
  Name := align(Name);
  filescan(4, CurrentFileAreaNum, '', Name, True, True, True, Config.GlobalDL, True);
end;

procedure getfileinfo;
var
  Name: String[15];
begin
  lil := 0;
  abort := False;
  Name := '';
  lprintn($336);
  inputset(LangStr($1F6), Name, 12,
    ['!', '#', '$', '%', '&', '(', ')', '-', '.', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
  if Name = '' then Exit;
  Name := align(Name);
  filescan(8, CurrentFileAreaNum, '', Name, True, False, True, True, True);
end;

procedure doallfiles(SkipPrompts, AllowCD: Boolean; Mask: astr);
var
  Area: Integer;
  AllAreas, IncludeCD: Boolean;
  Entry: FBRec;
  ChangedHere, ChangedTotal: Integer;

  procedure ProcessArea(Area: Integer);
  var
    SavedArea, Position: LongInt;
    Changed, First: Boolean;
  begin
    SavedArea := CurrentFileAreaNum;
    changefileboard(Area);
    First := True;
    if CurrentFileAreaNum = Area then
      if (not (fbcdrom in CurrentFileArea.FStatus)) or IncludeCD then
      begin
        if ChangedHere > 0 then nl;
        ChangedHere := 0;
        statline(LangStr($1F8));
        fiscan(CurrentFileAreaNum);
        OpenFile(FileBase, $42, SizeOf(FBRec));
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
    AllAreas := pynq(LangStr($328), False);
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
    if ChangedTotal > 0 then lprintn($334)
    else lprintn($335);
  end
  else nl;
end;

procedure dogifspecs(var Entry: FBRec; var First, Changed: Boolean);
var
  Width, Height, Colors: Word;
  Kind: String[7];
  Spec: String;
  Description: FileDescription;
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
    if Kind = 'NOTGIF' then lprintn($330)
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

procedure dodiz(var Entry: FBRec; var First, Changed: Boolean);
var
  Kind: Integer;
  Imported: Boolean;
  Description: FileDescription;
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

procedure dopoints(var Entry: FBRec; var First, Changed: Boolean);
var
  Points: Integer;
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
      aonoff(Points = 1, LangStr($58), LangStr($59)));
    Entry.FilePoints := Points;
    Changed := True;
  end;
end;

procedure dovalidate(var Entry: FBRec; var First, Changed: Boolean);
var
  Stamp: LongInt;
  DosStamp: Dos.DateTime;
  Converted: DateTimeRec;
  F: File;
begin
  lil := 0;
  if exist(CurrentFileArea.Path + sqoutsp(Entry.FileName)) then
  begin
    if offline in Entry.FileStatus then Changed := True;
    Exclude(Entry.FileStatus, offline);
    Assign(F, sqoutsp(CurrentFileArea.Path + Entry.FileName));
    OpenFile(F, $40, 1);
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
      sprint('`0E' + Entry.FileName + '  `0B' + LangStr($23F))
    else
      sprint('`0E' + Entry.FileName + '  `0B' + FormatTimeStamp('%m/%d/%Y', Entry.FileDate) +
        ', ' + cstrl(Entry.Size) + ' ' + aonoff(Entry.Size = 1, LangStr($56), LangStr($57)));
  end;
end;

procedure dorezip(var Entry: FBRec; var First, Changed: Boolean);
var
  Kind: Byte;
  Reserved: Byte; { Original frame slot. }
  Description: FileDescription;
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

procedure addgifspecs;
begin
  lprintn($331);
  FileEditAction := dogifspecs;
  doallfiles(False, True, '');
end;

procedure adddiz;
begin
  lprintn($333);
  FileEditAction := dodiz;
  doallfiles(False, True, '');
end;

procedure recalcpoints;
begin
  lprintn($332);
  FileEditAction := dopoints;
  doallfiles(False, True, '');
end;

procedure validatefiles;
begin
  lprintn($32F);
  FileEditAction := dovalidate;
  doallfiles(False, True, '');
end;

procedure rezipstuff;
var
  Mask, Extensions: astr;
begin
  FileEditAction := dorezip;
  gfn(Mask, LangStr($398));
  Extensions := listarctypes;
  if Extensions = '' then lprintn($636)
  else
  begin
    lpromptn($637);
    sprint(Extensions);
    nl;
    TargetExtension := '';
    inputset(LangStr($639), TargetExtension, 3,
      ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
    if arctype(TargetExtension) = 0 then lprintn($63A)
    else if TargetExtension <> '' then
    begin
      TargetArchive := arctype(TargetExtension);
      ArchiveOption := pynq(LangStr($399), False);
      doallfiles(False, False, Mask);
    end;
  end;
end;

procedure newfbases;
var
  Area, SavedArea: Integer;
  SavedScan: Boolean;
  Count: Integer;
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
        if Count = 0 then lprintn($2E9);
        lprintn($2EA);
        Inc(Count);
      end;
  end;
  if Count = 0 then lprintn($2EB);
  ScanAreaLoad := SavedScan;
  loadfileboard(SavedArea);
end;

procedure convertarc(var Entry: FBRec; var Description: FileDescription;
  Extension: astr; KeepDate, Force: Boolean; var OK: Boolean);
var
  OldName, NewName: astr;
  FromKind, ToKind: Byte;
  F: File;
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
      lpromptn($2AF);
      OK := True;
      conva(OK, FromKind, ToKind, CurrentFileArea.Path, OldName, NewName);
      if OK then
      begin
        Assign(F, CurrentFileArea.Path + NewName);
        OpenFile(F, $42, 1);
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
          lprintn($2B1);
          initdesc(Entry, Description);
          OK := True;
        end
        else OK := False;
      end
      else
      begin
        lprintn($2B2);
        kill(CurrentFileArea.Path + NewName);
        syslog('Failed to convert "' + Entry.FileName + '" to ' + Common.Archive.Extension + ' format!');
      end;
    end;
  end
  else if KeepDate then begin end;
end;

end.
