with Ada.Characters.Handling;
with Ada.Strings.Fixed;

package body Guikit.Code_Highlight is

   use Ada.Characters.Handling;

   --  Reserved words, each between spaces, in lower case.
   Ada_Words : constant String :=
     " abort abs abstract accept access aliased all and array at begin body case constant declare delay delta"
     & " digits do else elsif end entry exception exit for function generic goto if in interface is limited"
     & " loop mod new not null of or others out overriding package parallel pragma private procedure protected"
     & " raise range record rem renames requeue return reverse select separate some subtype synchronized tagged"
     & " task terminate then type until use when while with xor ";

   C_Words : constant String :=
     " abstract async auto await bool break case catch chan char class const continue crate default defer"
     & " delete do double else enum export extends extern false final finally float fn for fun func function"
     & " go goto if impl implements import in inline instanceof int interface let long match mod mut namespace"
     & " new nil null nullptr object override package private protected pub public range return select self"
     & " short signed sizeof static struct super switch this throw trait true try type typedef typeof union"
     & " unsigned use using val var virtual void volatile when where while yield ";

   Python_Words : constant String :=
     " and as assert async await break case class continue def del elif else except false finally for from"
     & " global if import in is lambda match none nonlocal not or pass raise return self true try while with"
     & " yield ";

   Shell_Words : constant String :=
     " alias break case cd continue declare do done echo elif else esac exit export false fi for function if"
     & " in local readonly return set shift source then true unset until while ";

   Sql_Words : constant String :=
     " add all alter and as asc begin between by case check column commit constraint create cross database"
     & " default delete desc distinct drop else end exists foreign from full group having if in index inner"
     & " insert into is join key left like limit not null offset on or order outer primary references right"
     & " rollback select set table then transaction union unique update values view when where with ";

   Lua_Words : constant String :=
     " and break do else elseif end false for function goto if in local nil not or repeat return then true"
     & " until while ";

   Ruby_Words : constant String :=
     " alias and begin break case class def defined do else elsif end ensure false for if in module next nil"
     & " not or redo require rescue retry return self super then true undef unless until when while yield ";

   Perl_Words : constant String :=
     " and cmp continue die do else elsif eq for foreach ge gt if last le local lt my ne next no not or our"
     & " package print redo require return sub unless until use while xor ";

   Pascal_Words : constant String :=
     " and array as begin case class const constructor destructor div do downto else end except exports file"
     & " finalization finally for function goto if implementation in inherited initialization interface is"
     & " label library mod nil not object of or packed private procedure program property protected public"
     & " published raise record repeat set shl shr string then to try type unit until uses var while with xor ";

   Haskell_Words : constant String :=
     " case class data default deriving do else forall foreign hiding if import in infix infixl infixr"
     & " instance let module newtype of qualified then type where ";

   Powershell_Words : constant String :=
     " begin break catch class continue data do dynamicparam else elseif end enum exit filter finally for"
     & " foreach from function if in param process return switch throw trap try until using while ";

   Batch_Words : constant String :=
     " call cd defined do echo else endlocal equ errorlevel exist exit for geq goto gtr if in leq lss neq not"
     & " pause set setlocal shift start ";

   Value_Words : constant String := " true false null yes no on off none ";

   --  What a log calls an error, a warning and a success, in English and German.
   Failure_Words : constant String :=
     " err error errors fail failed failure failures fatal critical crit panic panicked exception aborted"
     & " segfault fehler fehlgeschlagen ";

   Caution_Words : constant String := " warn warning warnings warnung warnungen ";

   Success_Words : constant String := " ok pass passed success successful successfully succeeded erfolgreich ";

   Month_Words : constant String := " jan feb mar apr may jun jul aug sep oct nov dec ";

   function Is_Word (Words, Word : String) return Boolean is
     (Ada.Strings.Fixed.Index (Words, " " & To_Lower (Word) & " ") > 0);

   function Extension (File_Name : String) return String is
   begin
      for Index in reverse File_Name'Range loop
         if File_Name (Index) = '.' then
            return To_Lower (File_Name (Index + 1 .. File_Name'Last));
         elsif File_Name (Index) in '/' | '\' then
            exit;
         end if;
      end loop;
      return "";
   end Extension;

   function Base_Name (File_Name : String) return String is
   begin
      for Index in reverse File_Name'Range loop
         if File_Name (Index) in '/' | '\' then
            return To_Lower (File_Name (Index + 1 .. File_Name'Last));
         end if;
      end loop;
      return To_Lower (File_Name);
   end Base_Name;

   function Language_Of (File_Name : String; First_Line : String := "") return Language is
      Ext  : constant String := " " & Extension (File_Name) & " ";
      Name : constant String := Base_Name (File_Name);
      function Among (List : String) return Boolean is
        (Ext'Length > 2 and then Ada.Strings.Fixed.Index (List, Ext) > 0);
   begin
      if Among (" adb ads ada gpr ") then
         return Ada_Code;
      elsif Among (" c h cc cpp cxx hh hpp hxx java js jsx mjs ts tsx cs go rs swift kt kts php css scss dart ") then
         return C_Family;
      elsif Among (" py pyw pyi ") then
         return Python_Code;
      elsif Among (" sh bash zsh ksh fish mk cmake ") or else Name in "makefile" | "dockerfile" | "gnumakefile" then
         return Shell_Code;
      elsif Among (" toml ini cfg conf yaml yml properties desktop service env editorconfig gitignore ") then
         return Config_Text;
      elsif Among (" json jsonc webmanifest ") then
         return Json_Text;
      elsif Among (" xml html htm xhtml svg xsl xsd rss plist ") then
         return Markup_Text;
      elsif Among (" md markdown ") then
         return Markdown_Text;
      elsif Among (" sql ") then
         return Sql_Code;
      elsif Among (" lua ") then
         return Lua_Code;
      elsif Among (" rb rake gemspec ") or else Name in "rakefile" | "gemfile" then
         return Ruby_Code;
      elsif Among (" pl pm ") then
         return Perl_Code;
      elsif Among (" pas pp dpr lpr ") then
         return Pascal_Code;
      elsif Among (" hs lhs ") then
         return Haskell_Code;
      elsif Among (" tex sty cls ltx bib ") then
         return Tex_Text;
      elsif Among (" ps1 psm1 psd1 ") then
         return Powershell_Code;
      elsif Among (" bat cmd ") then
         return Batch_Text;
      elsif Among (" log ") or else Name = "syslog" or else Ada.Strings.Fixed.Index (Name, ".log.") > 0 then
         return Log_Text;
      elsif First_Line'Length > 2 and then First_Line (First_Line'First .. First_Line'First + 1) = "#!" then
         return (if Ada.Strings.Fixed.Index (First_Line, "python") > 0 then Python_Code
                 elsif Ada.Strings.Fixed.Index (First_Line, "ruby") > 0 then Ruby_Code
                 elsif Ada.Strings.Fixed.Index (First_Line, "perl") > 0 then Perl_Code
                 elsif Ada.Strings.Fixed.Index (First_Line, "lua") > 0 then Lua_Code
                 else Shell_Code);
      end if;
      return Plain_Text;
   end Language_Of;

   procedure Classify_Line
     (Lang  : Language;
      Line  : String;
      State : in out Line_State;
      Visit : not null access procedure (First, Last : Positive; Kind : Token_Kind))
   is
      Kinds : array (Line'Range) of Token_Kind := [others => Plain];
      Pos   : Natural := Line'First;

      function Word_Char (C : Character) return Boolean is
        (Is_Alphanumeric (C) or else C = '_' or else Character'Pos (C) >= 128);

      function Starts (Text : String; At_Index : Natural) return Boolean is
        (At_Index >= Line'First and then Text'Length <= Line'Last - At_Index + 1
         and then Line (At_Index .. At_Index + Text'Length - 1) = Text);

      procedure Mark (First, Last : Natural; Kind : Token_Kind) is
      begin
         for Index in First .. Natural'Min (Last, Line'Last) loop
            Kinds (Index) := Kind;
         end loop;
      end Mark;

      --  Mark from Pos to the end of Closer (or of the line) and move past it;
      --  Open is the state left when the line ends first.
      procedure Until_Closer (Closer : String; Kind : Token_Kind; Open : Line_State) is
         Found : constant Natural := Ada.Strings.Fixed.Index (Line (Pos .. Line'Last), Closer);
      begin
         if Found = 0 then
            Mark (Pos, Line'Last, Kind);
            Pos := Line'Last + 1;
            State := Open;
         else
            Mark (Pos, Found + Closer'Length - 1, Kind);
            Pos := Found + Closer'Length;
            State := Normal;
         end if;
      end Until_Closer;

      --  A quoted literal from Pos, ended by its quote or the line.
      procedure Quoted (Escapes : Boolean) is
         Quote : constant Character := Line (Pos);
         Stop  : Natural := Pos + 1;
      begin
         while Stop <= Line'Last and then Line (Stop) /= Quote loop
            Stop := Stop + (if Escapes and then Line (Stop) = '\' then 2 else 1);
         end loop;
         Mark (Pos, Stop, Text_Literal);
         Pos := Natural'Min (Stop, Line'Last) + 1;
      end Quoted;

      procedure Word (Words : String) is
         Stop : Natural := Pos;
      begin
         while Stop < Line'Last and then Word_Char (Line (Stop + 1)) loop
            Stop := Stop + 1;
         end loop;
         if Is_Digit (Line (Pos)) then
            --  A number goes on through its point, base and exponent.
            while Stop < Line'Last
              and then (Word_Char (Line (Stop + 1))
                        or else (Line (Stop + 1) in '.' | '#' and then Stop + 1 < Line'Last
                                 and then Is_Alphanumeric (Line (Stop + 2))))
            loop
               Stop := Stop + 1;
            end loop;
            Mark (Pos, Stop, Number);
         elsif Is_Word (Words, Line (Pos .. Stop)) then
            Mark (Pos, Stop, Keyword);
         end if;
         Pos := Stop + 1;
      end Word;

      --  Code in the common shape: comments, quoted literals, numbers, words.
      procedure Code
        (Words        : String;
         Line_Comment : String;
         Block_Open   : String := "";
         Block_Close  : String := "";
         Long_Quotes  : Boolean := False;
         Apostrophes  : Boolean := True;
         Escapes      : Boolean := True) is
      begin
         while Pos <= Line'Last loop
            if State = In_Block_Comment then
               Until_Closer (Block_Close, Comment, In_Block_Comment);
            elsif State = In_Long_Double then
               Until_Closer ("""""""", Text_Literal, In_Long_Double);
            elsif State = In_Long_Single then
               Until_Closer ("'''", Text_Literal, In_Long_Single);
            elsif Block_Open /= "" and then Starts (Block_Open, Pos) then
               --  Before the line comment: Lua's block opens with its mark.
               Mark (Pos, Pos + Block_Open'Length - 1, Comment);
               Pos := Pos + Block_Open'Length;
               State := In_Block_Comment;
            elsif Starts (Line_Comment, Pos)
              and then (Line_Comment /= "#" or else Pos = Line'First or else Line (Pos - 1) in ' ' | ASCII.HT)
            then
               Mark (Pos, Line'Last, Comment);
               Pos := Line'Last + 1;
            elsif Long_Quotes and then (Starts ("""""""", Pos) or else Starts ("'''", Pos)) then
               State := (if Line (Pos) = '"' then In_Long_Double else In_Long_Single);
               Mark (Pos, Pos + 2, Text_Literal);
               Pos := Pos + 3;
            elsif Line (Pos) = '"' or else (Line (Pos) = '`' and then Apostrophes) then
               Quoted (Escapes);
            elsif Line (Pos) = ''' then
               if Apostrophes then
                  Quoted (Escapes and then Words /= Shell_Words);
               elsif Pos + 2 <= Line'Last and then Line (Pos + 2) = ''' then
                  --  Ada: a character literal, not an attribute's tick.
                  Mark (Pos, Pos + 2, Text_Literal);
                  Pos := Pos + 3;
               else
                  Pos := Pos + 1;
               end if;
            elsif Word_Char (Line (Pos)) then
               Word (Words);
            else
               Pos := Pos + 1;
            end if;
         end loop;
      end Code;

      procedure Markup is
      begin
         while Pos <= Line'Last loop
            if State = In_Block_Comment then
               Until_Closer ("-->", Comment, In_Block_Comment);
            elsif Starts ("<!--", Pos) then
               State := In_Block_Comment;
            elsif Line (Pos) = '<' then
               --  A tag, with the quoted values in it.
               while Pos <= Line'Last and then Line (Pos) /= '>' loop
                  if Line (Pos) in '"' | ''' then
                     Quoted (Escapes => False);
                  else
                     Kinds (Pos) := Tag;
                     Pos := Pos + 1;
                  end if;
               end loop;
               if Pos <= Line'Last then
                  Kinds (Pos) := Tag;
                  Pos := Pos + 1;
               end if;
            else
               Pos := Pos + 1;
            end if;
         end loop;
      end Markup;

      function First_Mark return Natural is
      begin
         for Index in Line'Range loop
            if Line (Index) not in ' ' | ASCII.HT then
               return Index;
            end if;
         end loop;
         return 0;
      end First_Mark;

      procedure Config is
         Start : constant Natural := First_Mark;
      begin
         if Start = 0 then
            return;
         elsif Line (Start) in '#' | ';' then
            Mark (Start, Line'Last, Comment);
         elsif Line (Start) = '[' then
            Mark (Start, Line'Last, Tag);
         else
            --  A key up to its '=' or ':', then a value read as code.
            for Index in Start .. Line'Last loop
               if Line (Index) in '=' | ':' then
                  Mark (Start, Index - 1, Tag);
                  Pos := Index + 1;
                  exit;
               elsif Line (Index) in '"' | ''' then
                  exit;
               end if;
            end loop;
            Code (Value_Words, "#", Apostrophes => True, Escapes => False);
         end if;
      end Config;

      procedure Json is
      begin
         while Pos <= Line'Last loop
            if Line (Pos) = '"' then
               declare
                  From : constant Natural := Pos;
                  Next : Natural;
               begin
                  Quoted (Escapes => True);
                  Next := Pos;
                  while Next <= Line'Last and then Line (Next) = ' ' loop
                     Next := Next + 1;
                  end loop;
                  if Next <= Line'Last and then Line (Next) = ':' then
                     Mark (From, Pos - 1, Tag);
                  end if;
               end;
            elsif Starts ("//", Pos) then
               Mark (Pos, Line'Last, Comment);
               Pos := Line'Last + 1;
            elsif Word_Char (Line (Pos)) then
               Word (Value_Words);
            else
               Pos := Pos + 1;
            end if;
         end loop;
      end Json;

      procedure Markdown is
         Start : constant Natural := First_Mark;
      begin
         if Start /= 0 and then (Starts ("```", Start) or else Starts ("~~~", Start)) then
            State := (if State = In_Code_Fence then Normal else In_Code_Fence);
            Mark (Start, Line'Last, Text_Literal);
         elsif State = In_Code_Fence then
            Mark (Line'First, Line'Last, Text_Literal);
         elsif Start /= 0 and then Line (Start) = '#' then
            Mark (Start, Line'Last, Tag);
         elsif Start /= 0 and then Line (Start) = '>' then
            Mark (Start, Line'Last, Comment);
         else
            while Pos <= Line'Last loop
               if Line (Pos) = '`' then
                  Quoted (Escapes => False);
               else
                  Pos := Pos + 1;
               end if;
            end loop;
         end if;
      end Markdown;

      --  TeX: a comment from an unescaped '%', and commands as keywords.
      procedure Tex is
      begin
         while Pos <= Line'Last loop
            if Line (Pos) = '%' then
               Mark (Pos, Line'Last, Comment);
               Pos := Line'Last + 1;
            elsif Line (Pos) = '\' then
               declare
                  Stop : Natural := Pos + 1;
               begin
                  while Stop < Line'Last and then Is_Letter (Line (Stop)) and then Is_Letter (Line (Stop + 1)) loop
                     Stop := Stop + 1;
                  end loop;
                  --  A command's name, or the one character a '\' escapes.
                  Mark (Pos, Stop, (if Stop <= Line'Last and then Is_Letter (Line (Stop)) then Keyword else Plain));
                  Pos := Stop + 1;
               end;
            else
               Pos := Pos + 1;
            end if;
         end loop;
      end Tex;

      --  A batch file: a line that is a remark, else code.
      procedure Batch is
         Start : constant Natural := First_Mark;
      begin
         if Start /= 0
           and then (Starts ("::", Start)
                     or else (Start + 2 <= Line'Last and then To_Lower (Line (Start .. Start + 2)) = "rem"
                              and then (Start + 3 > Line'Last or else Line (Start + 3) = ' ')))
         then
            Mark (Start, Line'Last, Comment);
         else
            Code (Batch_Words, "::", Apostrophes => False, Escapes => False);
         end if;
      end Batch;

      --  A log's line: the times and [tags] it opens with, a "Label:" or a
      --  heading, then its words for errors, warnings and success, numbers,
      --  "quotes" and the key of a key=value.
      procedure Log is
         Start   : constant Natural := First_Mark;
         Last    : Natural := Line'Last;
         Leading : Boolean := True;   --  only times and tags so far
         After_0 : Boolean := False;  --  the word before was "0" or "no"
         None    : Boolean;           --  the line counts to 0, as "Errors: 0"

         --  A word goes on through what joins names, paths and versions, so
         --  no part of "my-errors.adb" is a word of its own.
         function Joined (C : Character) return Boolean is
           (Word_Char (C) or else C in '-' | '.' | '/' | '\' | '+' | '%' | '@' | '~' | '#' | '$' | '*');

         function Level_Of (Word : String) return Token_Kind is
           (if None or else After_0 then Plain
            elsif Is_Word (Failure_Words, Word) then Failure
            elsif Is_Word (Caution_Words, Word) then Caution
            elsif Is_Word (Success_Words, Word) then Text_Literal
            else Plain);

         --  12, 0.65, 1.1.0, 40%, 12ms, 0x7f3a.
         function Is_Number (Word : String) return Boolean is
            Units : Natural := 0;
         begin
            if not Is_Digit (Word (Word'First)) then
               return False;
            elsif Word'Length > 2 and then To_Lower (Word (Word'First .. Word'First + 1)) = "0x" then
               return (for all C of Word (Word'First + 2 .. Word'Last) => Is_Hexadecimal_Digit (C));
            end if;
            for C of Word loop
               if Is_Letter (C) or else C = '%' then
                  Units := Units + 1;
               elsif Units > 0 or else not (Is_Digit (C) or else C = '.') then
                  return False;
               end if;
            end loop;
            return Units <= 3;
         end Is_Number;

         --  The last character of a date or a time at From, or 0: digits held
         --  together by two marks, or by one ':'.
         function Time_End (From : Positive) return Natural is
            Stop  : Natural := From;
            Marks : Natural := 0;
         begin
            if not Is_Digit (Line (From)) then
               return 0;
            end if;
            while Stop <= Last and then (Is_Digit (Line (Stop)) or else Line (Stop) in
                                           '-' | '/' | ':' | '.' | ',' | '+' | 'T' | 'Z')
            loop
               Marks := Marks + (if Line (Stop) = ':' then 2 elsif Line (Stop) in '-' | '/' then 1 else 0);
               Stop := Stop + 1;
            end loop;
            Stop := Stop - 1;
            --  The mark after a time is not of it.
            while Stop > From and then Line (Stop) in ':' | ',' | '.' | '-' loop
               Marks := Marks - (if Line (Stop) = ':' then 2 elsif Line (Stop) = '-' then 1 else 0);
               Stop := Stop - 1;
            end loop;
            return (if Marks >= 2 and then (Stop = Last or else not Joined (Line (Stop + 1))) then Stop else 0);
         end Time_End;

         --  A [tag] at Pos: a level, a time (all digits), or a name.
         procedure Bracket is
            Stop : constant Natural := Ada.Strings.Fixed.Index (Line (Pos .. Last), "]");
         begin
            if Stop <= Pos + 1 then
               Leading := False;
               Pos := Pos + 1;
               return;
            end if;
            declare
               Inner : constant String := Ada.Strings.Fixed.Trim (Line (Pos + 1 .. Stop - 1), Ada.Strings.Both);
               Level : constant Token_Kind := Level_Of (Inner);
            begin
               Mark (Pos, Stop,
                     (if Level /= Plain then Level
                      elsif (for all C of Inner => not Is_Letter (C) or else C in 'T' | 'Z') then Comment
                      else Tag));
            end;
            Pos := Stop + 1;
         end Bracket;

         --  The word at Pos.
         procedure Log_Word is
            Stop  : Natural := Pos;
            Next  : Natural;
            Level : Token_Kind;
         begin
            while Stop < Last and then Joined (Line (Stop + 1)) loop
               Stop := Stop + 1;
            end loop;
            Next := Stop + 1;
            --  A sentence's stop is not of its last word.
            while Stop > Pos and then Line (Stop) = '.' loop
               Stop := Stop - 1;
            end loop;
            declare
               Word    : constant String := Line (Pos .. Stop);
               Letters : constant Boolean := (for all C of Word => Is_Letter (C) or else C in '_' | '-');
               Colon   : constant Boolean :=
                 Next <= Last and then Line (Next) = ':' and then (Next = Last or else Line (Next + 1) = ' ');
            begin
               Level := Level_Of (Word);
               if Level = Plain and then Word in "EE" | "WW" and then Pos > Line'First and then Line (Pos - 1) = '('
               then
                  Level := (if Word = "EE" then Failure else Caution);
               end if;
               if Level /= Plain then
                  Mark (Pos, Stop, Level);
               elsif Is_Number (Word) then
                  Mark (Pos, Stop, Number);
               elsif Leading and then Is_Letter (Word (Word'First)) and then Letters
                 and then (Colon or else (Pos = Line'First and then Stop = Last))
               then
                  Mark (Pos, Stop, Keyword);
               elsif Next < Last and then Line (Next) = '=' and then Line (Next + 1) not in '=' | ' ' then
                  Mark (Pos, Stop, Tag);
               end if;
               After_0 := Word = "0" or else To_Lower (Word) = "no";
            end;
            Leading := False;
            Pos := Next;
         end Log_Word;
      begin
         while Last >= Line'First and then Line (Last) in ' ' | ASCII.HT | ASCII.CR loop
            Last := Last - 1;
         end loop;
         if Start = 0 or else Last < Start then
            return;
         elsif Starts ("==", Start) then
            Mark (Start, Last, Keyword);
            return;
         end if;
         None := Last - Start >= 3 and then Line (Last - 2 .. Last) = ": 0";
         Pos := Start;

         --  A system log's "Dec 28 12:00:01".
         if Last - Start >= 14 and then Is_Word (Month_Words, Line (Start .. Start + 2))
           and then Line (Start + 3) = ' ' and then Line (Start + 6) = ' ' and then Time_End (Start + 7) > 0
         then
            Pos := Time_End (Start + 7) + 1;
            Mark (Start, Pos - 1, Comment);
         end if;

         while Pos <= Last loop
            if Leading and then Time_End (Pos) > 0 then
               declare
                  Stop : constant Natural := Time_End (Pos);
               begin
                  Mark (Pos, Stop, Comment);
                  Pos := Stop + 1;
               end;
            elsif Leading and then Line (Pos) = '[' then
               Bracket;
            elsif Line (Pos) = '"' and then Pos < Last
              and then Ada.Strings.Fixed.Index (Line (Pos + 1 .. Last), """") > 0
            then
               Quoted (Escapes => True);
               Leading := False;
            elsif Joined (Line (Pos)) then
               Log_Word;
            else
               if Line (Pos) not in ' ' | ASCII.HT | ':' then
                  Leading := False;
               end if;
               Pos := Pos + 1;
            end if;
         end loop;
      end Log;

      Run_First : Natural := Line'First;
   begin
      if Line'Length = 0 then
         return;
      end if;
      case Lang is
         when Plain_Text    => null;
         when Ada_Code      => Code (Ada_Words, "--", Apostrophes => False, Escapes => False);
         when C_Family      => Code (C_Words, "//", "/*", "*/");
         when Python_Code   => Code (Python_Words, "#", Long_Quotes => True);
         when Shell_Code    => Code (Shell_Words, "#");
         when Config_Text   => Config;
         when Json_Text     => Json;
         when Markup_Text   => Markup;
         when Markdown_Text => Markdown;
         when Sql_Code      => Code (Sql_Words, "--", "/*", "*/", Escapes => False);
         when Lua_Code      => Code (Lua_Words, "--", "--[[", "]]");
         when Ruby_Code     => Code (Ruby_Words, "#");
         when Perl_Code     => Code (Perl_Words, "#");
         when Pascal_Code   => Code (Pascal_Words, "//", "{", "}", Escapes => False);
         when Haskell_Code  => Code (Haskell_Words, "--", "{-", "-}", Apostrophes => False);
         when Tex_Text      => Tex;
         when Powershell_Code => Code (Powershell_Words, "#", "<#", "#>", Escapes => False);
         when Batch_Text    => Batch;
         when Log_Text      => Log;
      end case;

      for Index in Line'Range loop
         if Index = Line'Last or else Kinds (Index + 1) /= Kinds (Index) then
            Visit (Run_First, Index, Kinds (Index));
            Run_First := Index + 1;
         end if;
      end loop;
   end Classify_Line;

end Guikit.Code_Highlight;
