with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Calendar;
with Ada.Strings.Fixed;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

with Guikit.Display_Text;
with Guikit.Locales;
with Guikit.Localization;

--  Formats with the i18n checkout's CLDR data (../../i18n/share/i18n from
--  the tests folder) and the fixture catalogues under fixtures/localization.
--  Times are local wall-clock times on days far from a daylight-saving change.
package body Guikit_Suite.Display_Text is

   use AUnit.Assertions;
   use type Ada.Calendar.Time;

   package D renames Guikit.Display_Text;

   --  Text as UTF-8: the source's own literals are decoded by -gnatW8.
   function U (Text : Wide_Wide_String) return String is (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Text));

   procedure Assert_Equal (Actual, Expected, Message : String) is
   begin
      Assert (Actual = Expected, Message & ": got """ & Actual & """, expected """ & Expected & """");
   end Assert_Equal;

   procedure Prepare is
   begin
      Guikit.Locales.Locate_Locale_Data ("../../i18n/share/i18n");
      Guikit.Localization.Configure
        (Catalogue        => "fixtures/localization/app.catalog",
         Locale_Directory => "fixtures/localization/locales",
         Prefix           => "app");
   end Prepare;

   --  A local wall-clock time.
   function Local (Year, Month, Day, Hour, Minute, Second : Natural) return Ada.Calendar.Time is
     (Ada.Calendar.Time_Of (Year, Month, Day, Duration (Hour * 3600 + Minute * 60 + Second)));

   type Display_Text_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Display_Text_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Display_Text_Test_Case);

   procedure Test_Numbers (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Dates (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Display_Text_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit display text");
   end Name;

   overriding procedure Register_Tests (T : in out Display_Text_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Numbers'Access, "sizes, grouped numbers and digits in en, de and ar");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Dates'Access, "dates, clock times, relative times and calendar days");
   end Register_Tests;

   procedure Test_Numbers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Prepare;
      Assert_Equal (D.Size_Text (4_500_000, "en"), "4.5 MB", "an English size");
      Assert_Equal (D.Size_Text (4_500_000, "de"), "4,5 MB", "a German size");
      Assert_Equal (D.Size_Text (4_500_000, "ar"), U ("٤٫٥ م.ب"), "an Arabic size");
      Assert_Equal (D.Size_Text (-5, "de"), "-5 Bytes", "a negative count in the catalogue's unit");
      Assert_Equal (D.Grouped_Integer_Text (1_234_567, "en"), "1,234,567", "English grouping");
      Assert_Equal (D.Grouped_Integer_Text (1_234_567, "de"), "1.234.567", "German grouping");
      Assert_Equal (D.Grouped_Integer_Text (1_234_567, "ar"), U ("١٬٢٣٤٬٥٦٧"), "Arabic digits and grouping");
      Assert_Equal (D.Grouped_Natural_Text (12_345, "de_DE.UTF-8"), "12.345", "a count, the locale normalized");
      Assert_Equal (D.Digits_Text (1920, "ar"), U ("١٩٢٠"), "Arabic digits, ungrouped");
      Assert_Equal (D.Digits_Text (1920, "de"), "1920", "a measure is not grouped");
   end Test_Numbers;

   procedure Test_Dates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Old : constant Ada.Calendar.Time := Local (2025, 11, 22, 9, 7, 3);
      Now : constant Ada.Calendar.Time := Local (2026, 2, 18, 14, 5, 9);

      function Contains (Text, Part : String) return Boolean is (Ada.Strings.Fixed.Index (Text, Part) > 0);
   begin
      Prepare;
      Assert_Equal (D.Full_Time_Text (Old, "de"), "22.11.2025 09:07:03", "a German medium date and time");
      Assert (Contains (D.Full_Time_Text (Old, "en"), "Nov 22, 2025") and then
              Contains (D.Full_Time_Text (Old, "en"), "9:07:03"), "an English medium date and time");
      Assert (Contains (D.Full_Time_Text (Old, "ar"), U ("٢٠٢٥")), "an Arabic date in Arabic digits");
      Assert_Equal (D.Clock_Time_Text (Old, "de"), "09:07:03", "a German clock time");
      Assert_Equal (D.Weekday_Key (Old), "time.weekday.saturday", "the weekday's key");
      Assert_Equal (D.Humanized_Time_Text (Now - 30.0, Now, "de"), "Jetzt", "within a minute");
      Assert_Equal (D.Humanized_Time_Text (Now - 7200.0, Now, "de"), "heute 12:05", "today, in CLDR's words");
      Assert_Equal (D.Humanized_Time_Text (Now - 86_400.0, Now, "de"), "gestern 14:05", "yesterday");
      Assert_Equal (D.Humanized_Time_Text (Old, Now, "de"), "22.11.2025 09:07", "beyond a week: the date");
      Assert (Contains (D.Humanized_Time_Text (Now - 7200.0, Now, "ar"), U ("اليوم")), "today in Arabic");
      Assert_Equal (D.Catalogue_Relative_Text (Now - 7200.0, Now, "de"), "Heute 12:05:09",
                    "today in the catalogue's words");
      Assert_Equal (D.Catalogue_Relative_Text (Now - 3.0 * 86_400.0, Now, "de"), "Sonntag 14:05:09",
                    "the weekday within a week");
      Assert_Equal
        (D.Catalogue_Relative_Text (Now - 7200.0, Now, "en"), "Today " & D.Clock_Time_Text (Now - 7200.0, "en"),
         "English catalogue words");
      Assert (D.Days_Between (Local (2026, 2, 18, 0, 0, 1), Local (2026, 2, 18, 23, 59, 59)) = 0, "the same day");
      Assert (D.Days_Between (Local (2026, 2, 17, 23, 59, 59), Local (2026, 2, 18, 0, 0, 1)) = 1, "the next day");
      Assert (D.Days_Between (Local (2026, 2, 18, 12, 0, 0), Local (2026, 2, 11, 12, 0, 0)) = -7, "a week before");
   end Test_Dates;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Display_Text_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Display_Text;
