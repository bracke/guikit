with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Hostkit.Desktop_Entries;
with Hostkit.Environment;
with Hostkit.Host;
with I18N.Data_Store;
with I18N.Locales;

package body Guikit.Locales is
   use Ada.Strings.Unbounded;

   --  Locale tags are ASCII: lowering them as Latin-1 changes nothing else.
   function Lower (Text : String) return String renames Ada.Characters.Handling.To_Lower;

   --  The glibc modifiers that name a script, and the subtag each names. One
   --  table answers both ways: Normalize_Locale reads a modifier's script
   --  from it and Posix_Locale_Of writes a script as its modifier, so a
   --  catalogue's locale and a desktop entry's postfix never disagree.
   type Script_Modifier is record
      Modifier : String (1 .. 10);
      Length   : Positive;
      Script   : String (1 .. 4);
   end record;

   Script_Modifiers : constant array (Positive range <>) of Script_Modifier :=
     [("latin     ", 5, "Latn"),
      ("cyrillic  ", 8, "Cyrl"),
      ("devanagari", 10, "Deva")];

   --  The script subtag a glibc locale modifier names (@latin is Latn), or "".
   function Script_Of_Modifier (Modifier : String) return String is
   begin
      for Entry_Of of Script_Modifiers loop
         if Entry_Of.Modifier (1 .. Entry_Of.Length) = Modifier then
            return Entry_Of.Script;
         end if;
      end loop;
      return "";
   end Script_Of_Modifier;

   --  The glibc modifier a script subtag is written as (Latn is latin), or "".
   function Modifier_Of_Script (Script : String) return String is
   begin
      for Entry_Of of Script_Modifiers loop
         if Entry_Of.Script = Script then
            return Entry_Of.Modifier (1 .. Entry_Of.Length);
         end if;
      end loop;
      return "";
   end Modifier_Of_Script;

   --  Whether a glibc modifier is a variant a locale keeps (ca_ES@valencia
   --  is ca-ES-valencia), and so, read back, is written as that modifier.
   function Is_Kept_Variant (Name : String) return Boolean is (Name = "valencia");

   function Language_Of (Tag : String) return String is
   begin
      for Index in Tag'Range loop
         if Tag (Index) in '-' | '_' then
            return Lower (Tag (Tag'First .. Index - 1));
         end if;
      end loop;
      return Lower (Tag);
   end Language_Of;

   function Posix_Locale_Of (Tag : String) return String is
      Language : Unbounded_String;
      Country  : Unbounded_String;
      Modifier : Unbounded_String;
      First    : Positive := Tag'First;
      Part     : Natural := 0;
   begin
      for Index in Tag'First .. Tag'Last + 1 loop
         if Index > Tag'Last or else Tag (Index) in '-' | '_' then
            declare
               Subtag : constant String := Tag (First .. Index - 1);
            begin
               Part := Part + 1;
               if Part = 1 then
                  Language := To_Unbounded_String (Subtag);
               elsif Subtag'Length = 4 then
                  --  A script.
                  Modifier := To_Unbounded_String (Modifier_Of_Script (Subtag));
               elsif Subtag'Length in 2 | 3 and then Country = "" then
                  --  A region: a country code, or an area number.
                  Country := To_Unbounded_String (Subtag);
               elsif Is_Kept_Variant (Lower (Subtag)) then
                  --  The one variant Normalize_Locale keeps: back to its
                  --  POSIX modifier.
                  Modifier := To_Unbounded_String (Lower (Subtag));
               end if;
            end;
            First := Index + 1;
         end if;
      end loop;
      return To_String (Language)
        & (if Country = "" then "" else "_" & To_String (Country))
        & (if Modifier = "" then "" else "@" & To_String (Modifier));
   end Posix_Locale_Of;

   function Normalize_Locale (Value : String) return String is
      Raw  : constant String := Ada.Strings.Fixed.Trim (Value, Ada.Strings.Both);
      Last : Natural := Raw'Last;

      --  The @modifier (sr_RS.UTF-8@latin), lower case, or "".
      function Modifier return String is
      begin
         for At_Sign in Raw'Range loop
            if Raw (At_Sign) = '@' then
               for Index in At_Sign + 1 .. Raw'Last loop
                  if Raw (Index) = '.' then
                     return Lower (Raw (At_Sign + 1 .. Index - 1));
                  end if;
               end loop;
               return Lower (Raw (At_Sign + 1 .. Raw'Last));
            end if;
         end loop;
         return "";
      end Modifier;

      --  The script subtag a well-known glibc modifier names, or "".
      function Modifier_Script return String is (Script_Of_Modifier (Modifier));

      --  The variant subtag a well-known glibc modifier names, or "".
      function Modifier_Variant return String is
        (if Is_Kept_Variant (Modifier) then Modifier else "");

      --  A name that can only be a locale's: subtags of ASCII letters and
      --  digits, none empty, separated by '_' or '-'.
      function Well_Formed (Base : String) return Boolean is
        (Base'Length > 0
         and then Base (Base'First) not in '_' | '-'
         and then Base (Base'Last) not in '_' | '-'
         and then (for all Index in Base'Range =>
                     Base (Index) in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9'
                     or else (Base (Index) in '_' | '-'
                              and then Index < Base'Last
                              and then Base (Index + 1) not in '_' | '-')));
   begin
      --  The normalized value is remembered and is also part of a catalogue's
      --  path: keep it a small locale identifier, never a path or an
      --  unbounded cache key.
      if Raw'Length = 0 or else Raw'Length > 64 then
         return "en";
      end if;

      --  The codeset (.UTF-8) and the modifier (@latin) are no subtags.
      for Index in Raw'Range loop
         if Raw (Index) in '.' | '@' then
            Last := Index - 1;
            exit;
         end if;
      end loop;

      declare
         Base : constant String := Raw (Raw'First .. Last);
      begin
         if Base = "C" or else Base = "POSIX" or else not Well_Formed (Base) then
            return "en";
         end if;

         declare
            --  i18n's canonical form: hyphens, BCP 47 casing, CLDR's language
            --  aliases (iw is he, sh is sr-Latn).
            Canonical : constant String := I18N.Locales.Canonicalize (Base);
            Dash      : constant Natural := Ada.Strings.Fixed.Index (Canonical, "-");
            Language  : constant Natural := (if Dash = 0 then Canonical'Last else Dash - 1);
            Rest      : constant String := Canonical (Language + 1 .. Canonical'Last);
            --  Whether the subtag after the language is a script (Latn).
            Has_Script : constant Boolean :=
              Rest'Length >= 5
              and then (Rest'Length = 5 or else Rest (Rest'First + 5) = '-')
              and then (for all C of Rest (Rest'First + 1 .. Rest'First + 4) => C in 'A' .. 'Z' | 'a' .. 'z');
            --  A modifier naming a script or a variant is kept, as the
            --  catalogues spell it; the others (euro, say) say nothing a
            --  catalogue differs by.
            Script  : constant String :=
              (if Has_Script or else Modifier_Script = "" then "" else "-" & Modifier_Script);
            Variant : constant String := (if Modifier_Variant = "" then "" else "-" & Modifier_Variant);
         begin
            return Canonical (Canonical'First .. Language) & Script & Rest & Variant;
         end;
      end;
   end Normalize_Locale;

   --  An environment variable's value, or "" when it is unset.
   function Variable (Name : String) return String is
      Found : Boolean;
      Value : constant String := Hostkit.Environment.Value (Name, Found);
   begin
      return (if Found then Value else "");
   end Variable;

   --  A variable's locale, normalized, or "" when it is unset or blank.
   function Variable_Locale (Name : String) return String is
      Value : constant String := Ada.Strings.Fixed.Trim (Variable (Name), Ada.Strings.Both);
   begin
      return (if Value = "" then "" else Normalize_Locale (Value));
   end Variable_Locale;

   --  Whether a locale name is the portable locale (C, POSIX, or empty),
   --  which says nothing about how dates and numbers are written.
   function Portable_Locale (Value : String) return Boolean is
      Raw  : constant String := Ada.Strings.Fixed.Trim (Value, Ada.Strings.Both);
      Last : Natural := Raw'Last;
   begin
      for Index in Raw'Range loop
         if Raw (Index) in '.' | '@' then
            Last := Index - 1;
            exit;
         end if;
      end loop;
      declare
         Base : constant String := Raw (Raw'First .. Last);
      begin
         return Base = "" or else Base = "C" or else Base = "POSIX";
      end;
   end Portable_Locale;

   --  Whether the variable is set to the portable locale.
   function Variable_Is_Portable (Name : String) return Boolean is
      Found : Boolean;
      Value : constant String := Hostkit.Environment.Value (Name, Found);
   begin
      return Found and then Portable_Locale (Value);
   end Variable_Is_Portable;

   --  The host's own locale setting, normalized: Hostkit reads the Windows
   --  and macOS settings and answers "" on POSIX, where the locale lives in
   --  the environment.
   function Native_Locale return String is
      Raw : constant String := Hostkit.Host.Native_Locale;
   begin
      return (if Raw = "" then "" else Normalize_Locale (Raw));
   end Native_Locale;

   --  The three locales, each worked out on first use.
   type Locale_Category is (Message_Category, Time_Category, Number_Category);

   type Locale_Memo is record
      Valid : Boolean := False;
      Value : Unbounded_String;
   end record;

   Memos : array (Locale_Category) of Locale_Memo;

   --  A category's locale afresh. The variables decide by POSIX's precedence
   --  (Hostkit.Desktop_Entries.Locale_Variable), with one difference for
   --  dates and numbers: a portable LANG (C, POSIX) says nothing about them,
   --  so the desktop's configured formats come before it. The message
   --  locale takes such a LANG as English. Then the host's own setting.
   function Resolve (Category : Locale_Category) return String is
   begin
      if Category = Message_Category then
         declare
            Value : constant String := Hostkit.Desktop_Entries.Message_Locale;
         begin
            if Value /= "" then
               return Normalize_Locale (Value);
            end if;
         end;
      else
         declare
            Decider : constant String :=
              Hostkit.Desktop_Entries.Locale_Variable
                ((if Category = Time_Category then "LC_TIME" else "LC_NUMERIC"));
            Value   : constant String := (if Decider = "" then "" else Variable_Locale (Decider));
            Lang    : constant String := (if Decider = "LANG" then Value else "");
         begin
            if Value /= "" and then not (Decider = "LANG" and then Variable_Is_Portable ("LANG")) then
               return Value;
            end if;
            declare
               --  Where the desktop keeps its formats is the host's to know.
               Configured : constant String :=
                 Hostkit.Host.Configured_Format_Locale
                   ((if Category = Time_Category then Hostkit.Host.Time_Formats else Hostkit.Host.Number_Formats),
                    Variable ("HOME"));
            begin
               if Configured /= "" then
                  return Normalize_Locale (Configured);
               elsif Lang /= "" then
                  return Lang;
               end if;
            end;
         end;
      end if;
      declare
         Native : constant String := Native_Locale;
      begin
         return (if Native = "" then "en" else Native);
      end;
   end Resolve;

   function Remembered (Category : Locale_Category) return String is
   begin
      if not Memos (Category).Valid then
         Memos (Category) := (Valid => True, Value => To_Unbounded_String (Resolve (Category)));
      end if;
      return To_String (Memos (Category).Value);
   end Remembered;

   function System_Locale return String is (Remembered (Message_Category));

   function System_Time_Locale return String is (Remembered (Time_Category));

   function System_Number_Locale return String is (Remembered (Number_Category));

   procedure Reread_Locale_Environment is
   begin
      Memos := [others => (Valid => False, Value => Null_Unbounded_String)];
   end Reread_Locale_Environment;

   function Layout_Is_Right_To_Left return Boolean is (I18N.Locales.Is_Right_To_Left (System_Locale));

   procedure Locate_Locale_Data (Directory : String) is
   begin
      if Directory /= "" and then Ada.Directories.Exists (Directory) then
         I18N.Data_Store.Configure_Data_Dir (Directory);
      end if;
   end Locate_Locale_Data;

end Guikit.Locales;
