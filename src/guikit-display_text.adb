with Ada.Calendar.Arithmetic;
with Ada.Calendar.Formatting;
with Ada.Calendar.Time_Zones;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Humanize.Bytes;
with Humanize.Datetimes;
with Humanize.Status;
with I18N.Date_Time_Format;
with I18N.Number_Format;

with Guikit.Locales;
with Guikit.Localization;

package body Guikit.Display_Text is
   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Humanize.Status.Status_Code;

   function Number_Locale (Locale : String) return String is
     (if Locale = "" then Guikit.Locales.System_Number_Locale else Guikit.Locales.Normalize_Locale (Locale));

   function Time_Locale (Locale : String) return String is
     (if Locale = "" then Guikit.Locales.System_Time_Locale else Guikit.Locales.Normalize_Locale (Locale));

   --  Value's decimal digits, with a minus before a negative one.
   function Plain (Value : Long_Long_Integer) return String is
     (Ada.Strings.Fixed.Trim (Long_Long_Integer'Image (Value), Ada.Strings.Left));

   function Grouped_Integer_Text (Value : Long_Long_Integer; Locale : String := "") return String is
      Text      : constant String := Plain (Value);
      --  CLDR's form: the locale's digits (Arabic-Indic in Arabic), its
      --  grouping and when it starts.
      Formatted : String (1 .. I18N.Number_Format.Max_Formatted_Length);
      Last      : Natural;
      Ok        : Boolean;
      Overflow  : Boolean;
   begin
      I18N.Number_Format.Format_Into (Text, Number_Locale (Locale), "", Formatted, Last, Ok, Overflow);
      if Ok and then not Overflow and then Last >= Formatted'First then
         return Formatted (Formatted'First .. Last);
      end if;
      --  Without the CLDR data: the plain digits, which no locale misreads.
      return Text;
   end Grouped_Integer_Text;

   function Digits_Text (Value : Natural; Locale : String := "") return String is
      Tag    : constant String := Number_Locale (Locale);
      Result : Unbounded_String;
   begin
      for Digit of Plain (Long_Long_Integer (Value)) loop
         Append (Result, I18N.Number_Format.Digit_Text (Tag, Digit));
      end loop;
      return To_String (Result);
   end Digits_Text;

   function Count_Text (Current : Natural; Total : Natural; Goes_On : Boolean := False) return String is
      function Image (Value : Natural) return String is
        (Ada.Strings.Fixed.Trim (Natural'Image (Value), Ada.Strings.Both));
      Ellipsis : constant String := [Character'Val (16#E2#), Character'Val (16#80#), Character'Val (16#A6#)];
   begin
      return Image (Current) & "/" & Image (Total) & (if Goes_On then Ellipsis else "");
   end Count_Text;

   function Size_Text (Value : Long_Long_Integer; Locale : String := "") return String is
      Tag : constant String := Number_Locale (Locale);
   begin
      if Value >= 0 and then Guikit.Localization.Humanize_Available then
         declare
            Result : constant Humanize.Status.Text_Result :=
              Humanize.Bytes.Format
                (Guikit.Localization.Humanize_Context (Tag),
                 Humanize.Bytes.Byte_Count (Value),
                 Humanize.Bytes.Decimal_Byte_Options);
         begin
            if Result.Status = Humanize.Status.Ok then
               return To_String (Result.Text);
            end if;
         end;
      end if;
      return Grouped_Integer_Text (Value, Tag) & " " & Guikit.Localization.Text ("details.size.unit.bytes", Tag);
   end Size_Text;

   --  A moment's local wall-clock fields, at the offset in force on that
   --  date (not today's: a summer date read in winter keeps its summer hour).
   function Civil (Moment : Ada.Calendar.Time) return Humanize.Datetimes.Civil_Date_Time is
      Year       : Ada.Calendar.Year_Number;
      Month      : Ada.Calendar.Month_Number;
      Day        : Ada.Calendar.Day_Number;
      Hour       : Ada.Calendar.Formatting.Hour_Number;
      Minute     : Ada.Calendar.Formatting.Minute_Number;
      Second     : Ada.Calendar.Formatting.Second_Number;
      Sub_Second : Ada.Calendar.Formatting.Second_Duration;
   begin
      Ada.Calendar.Formatting.Split
        (Moment, Year, Month, Day, Hour, Minute, Second, Sub_Second,
         Time_Zone => Ada.Calendar.Time_Zones.UTC_Time_Offset (Moment));
      return
        (Year => Year, Month => Month, Day => Day,
         Hour => Humanize.Datetimes.Hour_Number (Hour),
         Minute => Humanize.Datetimes.Minute_Number (Minute),
         Second => Humanize.Datetimes.Second_Number (Second));
   end Civil;

   --  Value's local wall-clock time in ISO 8601: "2026-11-22T14:05:09", or
   --  the clock alone.
   function Local_Iso_Text (Value : Ada.Calendar.Time; With_Date : Boolean) return String is
      function Two (Number : Natural) return String is
        ([Character'Val (Character'Pos ('0') + Number / 10 mod 10),
          Character'Val (Character'Pos ('0') + Number mod 10)]);
      Fields : constant Humanize.Datetimes.Civil_Date_Time := Civil (Value);
      Clock  : constant String :=
        Two (Natural (Fields.Hour)) & ":" & Two (Natural (Fields.Minute)) & ":" & Two (Natural (Fields.Second));
   begin
      return
        (if With_Date
         then Two (Fields.Year / 100) & Two (Fields.Year mod 100) & "-" & Two (Fields.Month) & "-"
              & Two (Fields.Day) & "T" & Clock
         else Clock);
   end Local_Iso_Text;

   --  Value in CLDR's medium form in Locale (normalized): the locale's own
   --  order, month names and hour cycle ("Nov 22, 2026, 2:05:09 PM",
   --  "22.11.2026, 14:05:09"), or ISO 8601 without the CLDR data.
   function Formatted_Time_Text (Value : Ada.Calendar.Time; With_Date : Boolean; Locale : String) return String is
      Iso      : constant String := Local_Iso_Text (Value, With_Date);
      Target   : String (1 .. I18N.Date_Time_Format.Max_Formatted_Length);
      Last     : Natural;
      Ok       : Boolean;
      Overflow : Boolean;
   begin
      if With_Date then
         --  Already local wall-clock time: given as UTC and written in UTC,
         --  it is not shifted to the locale's default zone.
         I18N.Date_Time_Format.Format_Date_Time_Into (Iso & "Z", Locale, "medium,UTC", Target, Last, Ok, Overflow);
      else
         I18N.Date_Time_Format.Format_Time_Into (Iso, Locale, "medium", Target, Last, Ok, Overflow);
      end if;
      if Ok and then not Overflow and then Last >= Target'First then
         return Target (Target'First .. Last);
      end if;
      --  Without the CLDR data: ISO 8601, which reads the same everywhere.
      return (if With_Date then Iso (Iso'First .. Iso'First + 9) & " " & Iso (Iso'First + 11 .. Iso'Last) else Iso);
   end Formatted_Time_Text;

   --  A time the calendar cannot split at its local offset (a timestamp at
   --  the edge of Ada.Calendar's range, 1901 or 2399, moved past it by the
   --  zone) has no text; drawing a tooltip must not fail on it.
   function Clock_Time_Text (Value : Ada.Calendar.Time; Locale : String := "") return String is
   begin
      return Formatted_Time_Text (Value, With_Date => False, Locale => Time_Locale (Locale));
   exception
      when Ada.Calendar.Time_Error | Constraint_Error =>
         return "";
   end Clock_Time_Text;

   function Full_Time_Text (Value : Ada.Calendar.Time; Locale : String := "") return String is
   begin
      return Formatted_Time_Text (Value, With_Date => True, Locale => Time_Locale (Locale));
   exception
      when Ada.Calendar.Time_Error | Constraint_Error =>
         return "";
   end Full_Time_Text;

   function Weekday_Key (Value : Ada.Calendar.Time) return String is
     (case Ada.Calendar.Formatting.Day_Of_Week (Value) is
         when Ada.Calendar.Formatting.Monday    => "time.weekday.monday",
         when Ada.Calendar.Formatting.Tuesday   => "time.weekday.tuesday",
         when Ada.Calendar.Formatting.Wednesday => "time.weekday.wednesday",
         when Ada.Calendar.Formatting.Thursday  => "time.weekday.thursday",
         when Ada.Calendar.Formatting.Friday    => "time.weekday.friday",
         when Ada.Calendar.Formatting.Saturday  => "time.weekday.saturday",
         when Ada.Calendar.Formatting.Sunday    => "time.weekday.sunday");

   function Day_Start (Value : Ada.Calendar.Time) return Ada.Calendar.Time is
      Year    : Ada.Calendar.Year_Number;
      Month   : Ada.Calendar.Month_Number;
      Day     : Ada.Calendar.Day_Number;
      Seconds : Ada.Calendar.Day_Duration;
   begin
      Ada.Calendar.Split (Value, Year, Month, Day, Seconds);
      return Ada.Calendar.Time_Of (Year, Month, Day);
   end Day_Start;

   --  Whole days between the two local midnights, rounded to the nearest:
   --  a 23- or 25-hour day leaves an hour over or short.
   function Days_Between (From, To : Ada.Calendar.Time) return Integer is
      Whole_Days : Ada.Calendar.Arithmetic.Day_Count;
      Seconds    : Duration;
      Leap       : Ada.Calendar.Arithmetic.Leap_Seconds_Count;
   begin
      Ada.Calendar.Arithmetic.Difference (Day_Start (To), Day_Start (From), Whole_Days, Seconds, Leap);
      return Integer (Whole_Days) + (if Seconds >= 43_200.0 then 1 elsif Seconds <= -43_200.0 then -1 else 0);
   end Days_Between;

   function Catalogue_Relative_Text
     (Value  : Ada.Calendar.Time;
      Now    : Ada.Calendar.Time;
      Locale : String)
      return String
   is
      Tag      : constant String := Time_Locale (Locale);
      Days_Ago : constant Integer := Days_Between (Value, Now);
   begin
      if Days_Ago = 0 then
         return Guikit.Localization.Text ("time.relative.today", Tag) & " " & Clock_Time_Text (Value, Tag);
      elsif Days_Ago = 1 then
         return Guikit.Localization.Text ("time.relative.yesterday", Tag) & " " & Clock_Time_Text (Value, Tag);
      elsif Days_Ago in 2 .. 6 then
         return Guikit.Localization.Text (Weekday_Key (Value), Tag) & " " & Clock_Time_Text (Value, Tag);
      end if;
      --  Older than a week, or in the future: the full date, built only here
      --  so recent times, which return above, never build it.
      return Full_Time_Text (Value, Tag);
   end Catalogue_Relative_Text;

   --  A time the calendar cannot handle around Now (a modification time
   --  centuries away: "-" overflows Duration past about 292 years, a split
   --  past the year range) is shown as its full date, or not at all: one odd
   --  stamp must not raise out of the frame being built.
   function Humanized_Time_Text
     (Value  : Ada.Calendar.Time;
      Now    : Ada.Calendar.Time;
      Locale : String := "")
      return String
   is
      Tag : constant String := Time_Locale (Locale);
   begin
      if Value > Now - 60.0 and then Value < Now + 60.0 then
         return Guikit.Localization.Text ("time.relative.now", Tag);
      elsif Guikit.Localization.Humanize_Available then
         --  CLDR's wording in every locale: "today 2:30 PM", "gestern 09:05",
         --  the weekday within a week, the date beyond it, the time in the
         --  region's own hour cycle.
         declare
            Result : constant Humanize.Status.Text_Result :=
              Humanize.Datetimes.Calendar_Clock_Label
                (Guikit.Localization.Humanize_Context (Tag), Civil (Value), Civil (Now));
         begin
            if Result.Status = Humanize.Status.Ok then
               return To_String (Result.Text);
            end if;
         end;
      end if;
      return Catalogue_Relative_Text (Value, Now, Tag);
   exception
      when Ada.Calendar.Time_Error | Constraint_Error =>
         return Full_Time_Text (Value, Tag);
   end Humanized_Time_Text;

end Guikit.Display_Text;
