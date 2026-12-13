with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

with Guikit.Locales;
with Guikit.Localization;

--  Renders from the catalogues under fixtures/localization: app.catalog
--  (English), and the shards app-de (German), app-de-AT (two Austrian
--  messages, one spelled as the English one), app-ar (Arabic) and app-fr,
--  which repeats a key and so does not load.
package body Guikit_Suite.Localization is

   use AUnit.Assertions;
   use Ada.Strings.Unbounded;

   --  Text as UTF-8: the source's own literals are decoded by -gnatW8.
   function U (Text : Wide_Wide_String) return String is (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Text));

   Traced : Unbounded_String;

   procedure Record_Trace (Message : String) is
   begin
      Append (Traced, Message & ASCII.LF);
   end Record_Trace;

   --  The fixture catalogues, with the application's name as a verbatim
   --  name and the skipped shards reported to Traced.
   procedure Configure_Fixtures is
   begin
      Traced := Null_Unbounded_String;
      Guikit.Localization.Configure
        (Catalogue        => "fixtures/localization/app.catalog",
         Locale_Directory => "fixtures/localization/locales",
         Prefix           => "app",
         Names            => [Guikit.Localization.Argument_Of ("app", "Demo")],
         Trace            => Record_Trace'Access);
   end Configure_Fixtures;

   procedure Assert_Equal (Actual, Expected, Message : String) is
   begin
      Assert (Actual = Expected, Message & ": got """ & Actual & """, expected """ & Expected & """");
   end Assert_Equal;

   type Localization_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Localization_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Localization_Test_Case);

   procedure Test_Locale_Names (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_System_Locales (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Arguments (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Base_Catalogue_Only (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Localization_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit locales and localization");
   end Name;

   overriding procedure Register_Tests (T : in out Localization_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Locale_Names'Access, "locale names normalize and spell back as POSIX");
      Register_Routine (T, Test_System_Locales'Access, "the process's locales come from LC_ALL, RTL from Arabic");
      Register_Routine
        (T, Test_Fallback'Access, "a region falls back to its language, an unknown locale to English");
      Register_Routine (T, Test_Arguments'Access, "messages with arguments, verbatim names and plurals");
      Register_Routine (T, Test_Base_Catalogue_Only'Access, "an application with a base catalogue alone");
   end Register_Tests;

   procedure Test_Locale_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      function N (Value : String) return String renames Guikit.Locales.Normalize_Locale;
      function P (Tag : String) return String renames Guikit.Locales.Posix_Locale_Of;
   begin
      Assert_Equal (N ("de_DE.UTF-8"), "de-DE", "the codeset goes, the country stays");
      Assert_Equal (N ("sr_RS.UTF-8@latin"), "sr-Latn-RS", "a script modifier becomes the script subtag");
      Assert_Equal (N ("ca_ES@valencia"), "ca-ES-valencia", "valencia is kept as a variant");
      Assert_Equal (N ("de_DE@euro"), "de-DE", "another modifier goes");
      Assert_Equal (N ("iw_IL"), "he-IL", "CLDR's aliases apply");
      Assert_Equal (N ("C"), "en", "the portable locale is English");
      Assert_Equal (N (""), "en", "no locale is English");
      Assert_Equal (N ("../../etc/passwd"), "en", "a path is no locale");
      Assert_Equal (P ("sr-Latn-RS"), "sr_RS@latin", "a script goes back to its modifier");
      Assert_Equal (P ("zh-Hant-TW"), "zh_TW", "another script is left out");
      Assert_Equal (P ("ca-ES-valencia"), "ca_ES@valencia", "the variant goes back to its modifier");
      Assert_Equal (Guikit.Locales.Language_Of ("pt_BR"), "pt", "the language subtag");
   end Test_Locale_Names;

   procedure Test_System_Locales (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Saved_Set : constant Boolean := Ada.Environment_Variables.Exists ("LC_ALL");
      Saved     : constant String := (if Saved_Set then Ada.Environment_Variables.Value ("LC_ALL") else "");
   begin
      Ada.Environment_Variables.Set ("LC_ALL", "de_AT.UTF-8");
      Guikit.Locales.Reread_Locale_Environment;
      Assert_Equal (Guikit.Locales.System_Locale, "de-AT", "LC_ALL decides the message locale");
      Assert_Equal (Guikit.Locales.System_Time_Locale, "de-AT", "LC_ALL decides the date locale");
      Assert_Equal (Guikit.Locales.System_Number_Locale, "de-AT", "LC_ALL decides the number locale");
      Assert (not Guikit.Locales.Layout_Is_Right_To_Left, "German reads left to right");
      Ada.Environment_Variables.Set ("LC_ALL", "ar_EG.UTF-8");
      Guikit.Locales.Reread_Locale_Environment;
      Assert (Guikit.Locales.Layout_Is_Right_To_Left, "Arabic reads right to left");
      if Saved_Set then
         Ada.Environment_Variables.Set ("LC_ALL", Saved);
      else
         Ada.Environment_Variables.Clear ("LC_ALL");
      end if;
      Guikit.Locales.Reread_Locale_Environment;
   end Test_System_Locales;

   procedure Test_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      function Text (Key, Locale : String) return String is (Guikit.Localization.Text (Key, Locale));
   begin
      Configure_Fixtures;
      Assert_Equal (Text ("app.greeting", "en"), "Hello", "English");
      Assert_Equal (Text ("app.greeting", "de"), "Hallo", "German");
      Assert_Equal (Text ("app.greeting", "de_AT.UTF-8"), "Servus", "the region's own message");
      Assert_Equal (Text ("app.colour", "de-AT"), "color",
                    "a regional message spelled as the English one is still the region's");
      Assert_Equal (Text ("app.farewell", "de-AT"), U ("Tschüss"), "what the region lacks comes from its language");
      Assert_Equal (Text ("app.greeting", "de-CH"), "Hallo", "a region without a shard takes its language's");
      Assert_Equal (Text ("app.greeting", "ja"), "Hello", "an unknown locale takes English");
      Assert_Equal (Text ("app.greeting", "fr"), "Hello", "a shard that does not load leaves English");
      Assert (Ada.Strings.Fixed.Index (To_String (Traced), "app-fr.catalog") > 0,
              "the shard that did not load is reported");
      Assert_Equal (Text ("no.such.key", "de"), "no.such.key", "a key no catalogue holds shows as the key");
      Assert_Equal (Text ("app.greeting", "ar"), U ("مرحبا"), "Arabic");
   end Test_Fallback;

   procedure Test_Arguments (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package L renames Guikit.Localization;
   begin
      Configure_Fixtures;
      Assert_Equal (L.Text ("app.opened", "name", "x.tar", "en"), "Opened x.tar.", "an argument in English");
      Assert_Equal (L.Text ("app.opened", "name", "x.tar", "de-AT"), "x.tar ge" & U ("ö") & "ffnet.",
                    "an argument message the region lacks comes from its language");
      Assert_Equal (L.Text ("app.opened", "name", "x.tar", "ar-EG"), U ("فُتح ") & "x.tar.", "in Arabic");
      Assert_Equal (L.Text ("app.about", "de"), "About Demo", "a verbatim name fills its placeholder");
      Assert_Equal (L.Text ("app.about", "app", "Other", "de"), "About Other", "a caller's argument wins");
      Assert_Equal (L.Label_Value ("Size", "12", "de"), "Size: 12", "a label and its value");
      Assert_Equal (L.Count_Text ("app.items", 1, "de"), "1 Element", "German singular");
      Assert_Equal (L.Count_Text ("app.items", 5, "de-AT"), "5 Elemente", "German plural, from the language");
      Assert_Equal (L.Count_Text ("app.items", 2, "en"), "2 items", "English plural");
      Assert_Equal (L.Count_Text ("app.items", 2, "ar"), "", "a language without the message keeps the caller's");
   end Test_Arguments;

   procedure Test_Base_Catalogue_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Guikit.Localization.Configure ("fixtures/localization/app.catalog");
      Assert_Equal (Guikit.Localization.Text ("app.greeting", "de"), "Hello", "no shards: every locale reads English");
      Assert_Equal (Guikit.Localization.Text ("app.opened", "name", "x", "de"), "Opened x.", "with an argument");
      Guikit.Localization.Configure ("fixtures/localization/missing.catalog");
      Assert_Equal (Guikit.Localization.Text ("app.greeting", "en"), "app.greeting", "no catalogue: the key");
      Configure_Fixtures;
   end Test_Base_Catalogue_Only;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Localization_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Localization;
