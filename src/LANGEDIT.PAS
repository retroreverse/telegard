unit LangEdit;

{ LANGUAGE.DAT editor. }
{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

uses Common;

var
  EditLanguage: LanguageRec;  { Working LanguageRec record }
  LanguageCount: Integer;  { Language count in LANGEDIT }

procedure lei(Before, Count: Integer);
procedure lepi(Source, Before: Integer);
procedure led(Index: Integer);
procedure lep(Source, Before: Integer);
procedure lem(Index: Word);
procedure languageedit;

implementation

uses
  SYSOP9, Common3, Sysop21;

{ Update EditLanguage.Desc and EditLanguage.CheckMenus during lei. }
procedure lei(Before, Count: Integer);
var
  I: Integer;
begin
  syslog('* Inserted new language');
  OpenFile(LangFile, 18, SizeOf(LanguageRec));
  for I := LanguageCount - 1 downto Before do
  begin
    Seek(LangFile, I);
    Read(LangFile, EditLanguage);
    Seek(LangFile, (I + 1) + (Count - 1));
    Write(LangFile, EditLanguage);
  end;
  FillChar(EditLanguage, SizeOf(LanguageRec), 0);
  EditLanguage.Desc := '<< New Language >>';
  EditLanguage.CheckMenus := True;
  EditLanguage.CheckText := True;
  for I := 1 to Count do
  begin
    Seek(LangFile, I - 1 + Before);
    Write(LangFile, EditLanguage);
  end;
  Close(LangFile);
  LanguageCount := LanguageCount + Count;
end;

{ Call OpenFile and syslog from lepi. }
procedure lepi(Source, Before: Integer);
var
  I: Integer;
begin
  OpenFile(LangFile, 18, SizeOf(LanguageRec));
  syslog('* Inserted new language (copied)');
  for I := LanguageCount - 1 downto Before do
  begin
    Seek(LangFile, I);
    Read(LangFile, EditLanguage);
    Seek(LangFile, I + 1);
    Write(LangFile, EditLanguage);
  end;
  Seek(LangFile, Source);
  Read(LangFile, EditLanguage);
  Seek(LangFile, Before);
  Write(LangFile, EditLanguage);
  Close(LangFile);
  Inc(LanguageCount);
end;

{ Call OpenFile and syslog from led. }
procedure led(Index: Integer);
var
  I: Integer;
begin
  OpenFile(LangFile, 16, SizeOf(LanguageRec));
  Seek(LangFile, Index);
  Read(LangFile, EditLanguage);
  Close(LangFile);
  nl;
  sprint('`07Selected language: `0E' + EditLanguage.Desc + ' (' +
    EditLanguage.FileName + ')');
  if pynq('`0CDelete this? [~&Y]: `0B', False) then
  begin
    syslog('* Deleted language: `0E' + EditLanguage.Desc);
    for I := Index to LanguageCount - 2 do
    begin
      OpenFile(LangFile, 18, SizeOf(LanguageRec));
      Seek(LangFile, I + 1);
      Read(LangFile, EditLanguage);
      Seek(LangFile, I);
      Write(LangFile, EditLanguage);
      Close(LangFile);
    end;
    OpenFile(LangFile, 18, SizeOf(LanguageRec));
    Seek(LangFile, LanguageCount - 1);
    Truncate(LangFile);
    Close(LangFile);
    Dec(LanguageCount);
  end;
end;

{ Update Step during lep. }
procedure lep(Source, Before: Integer);
var
  I, Step, Count: Integer;  { I, step and count for lep }
  Other: LanguageRec;  { Data read from LangFile }
begin
  OpenFile(LangFile, 18, SizeOf(LanguageRec));
  Seek(LangFile, Source);
  Read(LangFile, EditLanguage);
  Count := FileSize(LangFile);
  if Before > Source then Dec(Before);
  I := Source;
  if Source > Before then Step := -1
  else Step := 1;
  while I <> Before do
  begin
    if I + Step < Count then
    begin
      Seek(LangFile, I + Step);
      Read(LangFile, Other);
      Seek(LangFile, I);
      Write(LangFile, Other);
    end;
    Inc(I, Step);
  end;
  Seek(LangFile, Before);
  Write(LangFile, EditLanguage);
  Close(LangFile);
end;

{ Update Key and FileName during lem. }
procedure lem(Index: Word);
var
  ReservedA: array[1..128] of Byte; { Original frame slots. }
  FileName: String;  { File name for lem }
  ReservedB: array[1..1028] of Byte;  { Reserved storage }
  ReservedC: Byte;  { Reserved storage }
  Key: Char;  { Key for lem }
  ReservedD: Byte;  { Reserved storage }
begin
  Key := ' ';
  OpenFile(LangFile, 64, SizeOf(LanguageRec));
  Seek(LangFile, Index);
  Read(LangFile, EditLanguage);
  Close(LangFile);
  repeat
    if Key <> '?' then
    begin
      sysophead('Language Manager - Editing #' + cstrl(Index + 1) +
        ' of ' + cstrl(LanguageCount));
      printopt('1. Filename     : ', EditLanguage.FileName);
      printopt('2. Description  : ', EditLanguage.Desc);
      printopt('3. ACS          : ', qstr(EditLanguage.ACS));
      printopt('4. Text path    : ', aonoff(EditLanguage.TextPath <> '',
        qstr(EditLanguage.TextPath), '`0EUse default'));
      printopt('5. Text default : ', aonoff(EditLanguage.TextPath <> '',
        syn(EditLanguage.CheckText), '`0EN/A'));
      printopt('6. Menu path    : ', aonoff(EditLanguage.MenusPath <> '',
        qstr(EditLanguage.MenusPath), '`0EUse default'));
      printopt('7. Menu default : ', aonoff(EditLanguage.MenusPath <> '',
        syn(EditLanguage.CheckMenus), '`0EN/A'));
    end;
    getselection(Key, #13'QL1234567');
    case Key of
      '1':
        begin
          FileName := EditLanguage.FileName;
          inputset('`09Enter language filename: `1F', FileName, 8,
            ['!', '#', '$', '%', '&', '(', ')', '-', '0'..'9', '@', 'A'..'Z', '^', '_', '{', '}', '~']);
          if FileName <> '' then EditLanguage.FileName := FileName;
        end;
      '2': input('`09Enter language description: `1F', EditLanguage.Desc, 30, 0, 0);
      '3': inputdefault('`07Enter language ACS:~SM`09:`1F', EditLanguage.ACS);
      '4': inputpath('`07Enter language text path:~SM`09:`1F', EditLanguage.TextPath, 75, True);
      '5': if EditLanguage.TextPath <> '' then
        EditLanguage.CheckText := pynq('`0CUse default text path as fallback? [~&Y]: `0B', False);
      '6': inputpath('`07Enter language menus path:~SM`09:`1F', EditLanguage.MenusPath, 75, True);
      '7': if EditLanguage.MenusPath <> '' then
        EditLanguage.CheckMenus := pynq('`0CUse default menu path as fallback? [~&Y]: `0B', False);
      'Q':
        begin
          OpenFile(LangFile, 17, SizeOf(LanguageRec));
          Seek(LangFile, Index);
          Write(LangFile, EditLanguage);
          Close(LangFile);
        end;
    end;
  until (Key = 'Q') or HangUp;
end;

{ Update Key and LanguageCount during languageedit. }
procedure languageedit;
var
  Key: Char;  { Key for languageedit }
  Destination, Index: Word;  { Destination and index for languageedit }
  Reserved: String; { Original frame slot. }
begin
  Key := #0;
  OpenFile(LangFile, 64, SizeOf(LanguageRec));
  LanguageCount := FileSize(LangFile);
  Close(LangFile);
  repeat
    if Key <> '?' then
    begin
      sysophead('Language Manager');
      sprint('`09NNN Filename Description                    ACS');
      sprint('--- -------- ------------------------------ ------------------------------');
      Index := 0;
      abort := False;
      while (not HangUp) and ((not abort) and (Index < LanguageCount)) do
      begin
        OpenFile(LangFile, 64, SizeOf(LanguageRec));
        Seek(LangFile, Index);
        Read(LangFile, EditLanguage);
        Close(LangFile);
        print('`0B' + mln(cstrl(Index + 1), 3) + ' ' +
          mln(EditLanguage.FileName, 8) + ' `0E' +
          mln(EditLanguage.Desc, 30) + ' `0B' + mln(EditLanguage.ACS, 30));
        Inc(Index);
      end;
    end;
    nl;
    lprompt('`09Language manager (?=Help) : `0B');
    onek(Key, 'QCDIMP?'#13);
    nl;
    case Key of
      '?':
        begin
          keyprompt(18, 11, #13'Redisplay', 'Quit');
          keyprompt(18, 11, 'Copy language', 'Modify language');
          keyprompt(18, 11, 'Delete language', 'Position language');
          keyprompt(18, 11, 'Insert language', '');
        end;
      'C':
        if inwq('`09Copy which language (~&1-~&2): `1F', Index, 1, LanguageCount) then
          if inwq('`09Insert before which language (~&1-~&2): `1F', Destination, 1, LanguageCount + 1) then
            lepi(Index - 1, Destination - 1);
      'D':
        if LanguageCount > 0 then
          if inwq('`09Delete which language (~&1-~&2): `1F', Index, 1, LanguageCount) then
            led(Index - 1);
      'I':
        if inwq('`09Insert before which language (~&1-~&2): `1F', Index, 1, LanguageCount + 1) then
          if inwq('`09Insert how many languages (~&1-~&2): `1F', Destination, 1, 99) then
            lei(Index - 1, Destination)
          else lei(Index - 1, 1);
      'M':
        if inwq('`09Modify which language (~&1-~&2): `1F', Index, 1, LanguageCount) then
          lem(Index - 1);
      'P':
        if inwq('`09Move which language (~&1-~&2): `1F', Index, 1, LanguageCount) then
          if inwq('`09Move before which language (~&1-~&2): `1F', Destination, 1, LanguageCount + 1) then
            if (Destination <> Index) and (Index + 1 <> Destination) then
              lep(Index - 1, Destination - 1);
      'Q':
        begin
          OpenFile(LangFile, 16, SizeOf(LanguageRec));
          while (Key = 'Q') and (not Eof(LangFile)) do
          begin
            Read(LangFile, EditLanguage);
            if EditLanguage.FileName = '' then
            begin
              pausemsg('`0CFilename for ' + EditLanguage.Desc + '`0C is blank!');
              Key := '!';
            end;
          end;
          Close(LangFile);
        end;
    end;
  until (Key = 'Q') or HangUp;
end;

end.
