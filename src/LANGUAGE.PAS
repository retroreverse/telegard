unit Language;

{ Overlay 50: LANGUAGE.DAT selection and .TGL language file loading. }

{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

uses Common, Common3;

procedure SelectLanguage(var done: Boolean; var u: UserRec; auto: Boolean);
procedure InitLanguage(fn: String; noacs: Boolean);
procedure LoadLanguage(fn: String);

implementation
uses PROTLIST;


procedure SelectLanguage(var done: Boolean; var u: UserRec; auto: Boolean);
var
  first, last, i, choice: Byte;
  lang: LanguageRec;
begin
  OpenFile(LangFile, $40, SizeOf(LanguageRec));
  i := 0;
  last := 1;
  first := $FF;
  lprintn($14A);
  while not Eof(LangFile) do
  begin
    Seek(LangFile, i);
    Read(LangFile, lang);
    if aacs1(u, lang.acs, 1) and
       exist(Config.langpath + lang.filename + '.TGL') then
    begin
      clearparams;
      setparam(1, cstrl(i + 1));
      setparam(2, lang.desc);
      setparam(3, lang.filename);
      lprintn($14F);
      last := i + 1;
      if i + 1 < first then first := i + 1;
    end;
    Inc(i);
  end;
  done := False;
  repeat
    if iniq(LangStr($14B), choice, first, last) then
    begin
      nl;
      Seek(LangFile, choice - 1);
      Read(LangFile, lang);
      if aacs1(u, lang.acs, 1) and
         exist(Config.langpath + lang.filename + '.TGL') then
      begin
        if auto then
          done := True
        else
        begin
          clearparams;
          setparam(1, lang.desc);
          setparam(2, lang.filename);
          lprintn($14C);
          done := pynq(LangStr($14D), True);
        end;
        if done then
        begin
          CurLanguage := lang;
          u.language := CurLanguage.filename;
          LoadLanguage(CurLanguage.filename);
        end;
      end;
    end;
  until done or HangUp;
  Close(LangFile);
end;

procedure LoadLanguage(fn: String);
var
  f: file;
  w: Word;
begin
  Assign(f, Config.langpath + fn + '.TGL');
  OpenFile(f, $40, 1);
  BlockRead(f, LangIndex, $1000);
  BlockRead(f, LangText^, $FFFF, w);
  Close(f);
end;

procedure InitLanguage(fn: String; noacs: Boolean);
var
  found: Boolean;
begin
  clearparams;
  setparam(1, fn);
  found := False;
  OpenFile(LangFile, $40, SizeOf(LanguageRec));
  while not Eof(LangFile) and not found do
  begin
    Read(LangFile, CurLanguage);
    if CurLanguage.filename = fn then found := True;
  end;
  Close(LangFile);
  if not noacs then
    if not aacs(CurLanguage.acs) then found := False;
  if not found then
  begin
    if useron then
    begin
      lprintn($14E);
      ThisUser.language := '';
      SelectLanguage(found, ThisUser, False);
    end
    else
    begin
      OpenFile(LangFile, $42, SizeOf(LanguageRec));
      if FileSize(LangFile) = 0 then
      begin
        FillChar(CurLanguage, SizeOf(LanguageRec), 0);
        CurLanguage.filename := 'ENGLISH';
        CurLanguage.desc := 'English';
        CurLanguage.checktext := True;
        CurLanguage.checkmenus := True;
        Write(LangFile, CurLanguage);
      end
      else
        Read(LangFile, CurLanguage);
      Close(LangFile);
    end;
  end;
  LoadLanguage(CurLanguage.filename);
end;

end.
