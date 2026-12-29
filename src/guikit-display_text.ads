with Ada.Calendar;

package Guikit.Display_Text is
   --  The words and numbers an interface shows for a number, a byte size and a
   --  time, in the user's locale: numbers with the locale's digits and grouping
   --  (i18n's CLDR data), sizes in decimal units in CLDR's names through
   --  humanize ("4.5 MB", "4,5 Mo", "٤٫٥ م.ب"), a time as a listing shows it --
   --  now within a minute, today or yesterday and the clock time, the weekday
   --  within a week, the date beyond it -- and the full date and time in CLDR's
   --  medium form for a tooltip.
   --
   --  Without humanize's catalogue or the CLDR data, the application's own
   --  catalogue words and plain digits are used. Those words come from these
   --  keys, which the application's catalogue (Guikit.Localization) holds:
   --  time.relative.now, time.relative.today, time.relative.yesterday,
   --  time.weekday.monday .. time.weekday.sunday and details.size.unit.bytes.
   --
   --  Every Locale parameter takes a locale identifier, or "" for the process's
   --  number locale (numbers, sizes) or date locale (times) from Guikit.Locales.
   --  Main-thread only, like Guikit.Localization.

   --  Format a signed count with locale-specific digit grouping.
   --
   --  @param Value A number.
   --  @param Locale A locale, or "" for the number locale.
   --  @return It with the locale's digits and grouping ("12,345", "12.345").
   function Grouped_Integer_Text (Value : Long_Long_Integer; Locale : String := "") return String;

   --  Format a nonnegative count with locale-specific digit grouping.
   --
   --  @param Value A count.
   --  @param Locale A locale, or "" for the number locale.
   --  @return It with the locale's digits and grouping.
   function Grouped_Natural_Text (Value : Natural; Locale : String := "") return String is
     (Grouped_Integer_Text (Long_Long_Integer (Value), Locale));

   --  A whole number in the locale's digits, ungrouped: a measure such as an
   --  image's 1920 pixels, which no locale groups.
   --
   --  @param Value The number.
   --  @param Locale A locale, or "" for the number locale.
   --  @return Its digits as the locale writes them (Arabic-Indic in Arabic).
   function Digits_Text (Value : Natural; Locale : String := "") return String;

   --  Which one of how many, as 3/12: the match a search shows, a document's
   --  page.
   --
   --  @param Current Which one; 0 for none.
   --  @param Total How many there are.
   --  @param Goes_On More may be found: an ellipsis follows.
   --  @return The count.
   function Count_Text (Current : Natural; Total : Natural; Goes_On : Boolean := False) return String;

   --  Format a byte count for display using the requested locale.
   --
   --  @param Value A byte count.
   --  @param Locale A locale, or "" for the number locale.
   --  @return It as a size in decimal units, one decimal at most ("1.2 MB",
   --    "1,2 MB"); a negative count as grouped bytes.
   function Size_Text (Value : Long_Long_Integer; Locale : String := "") return String;

   --  Format the time of day in the local time zone.
   --
   --  @param Value The time.
   --  @param Locale A locale, or "" for the date locale.
   --  @return Its clock time in CLDR's medium form ("14:30:05", "2:30:05 PM");
   --    "" for a time the calendar cannot split at its local offset.
   function Clock_Time_Text (Value : Ada.Calendar.Time; Locale : String := "") return String;

   --  Format a local date and time together.
   --
   --  @param Value The time.
   --  @param Locale A locale, or "" for the date locale.
   --  @return Its full date and time in CLDR's medium form, at the local
   --    offset in force on that date; "" for a time the calendar cannot split
   --    at its local offset (the edge of Ada.Calendar's range).
   function Full_Time_Text (Value : Ada.Calendar.Time; Locale : String := "") return String;

   --  Look up the catalogue key for the local day of the week.
   --
   --  @param Value The time.
   --  @return The catalogue key of its weekday (time.weekday.monday ..).
   function Weekday_Key (Value : Ada.Calendar.Time) return String;

   --  A time as a listing shows it: now within a minute, today or yesterday
   --  and the clock time, the weekday within a week, the date beyond it, in
   --  humanize's CLDR wording, else the catalogue's (Catalogue_Relative_Text).
   --
   --  @param Value The time to show.
   --  @param Now The present.
   --  @param Locale A locale, or "" for the date locale.
   --  @return Its text; "" for a time the calendar cannot split.
   function Humanized_Time_Text
     (Value  : Ada.Calendar.Time;
      Now    : Ada.Calendar.Time;
      Locale : String := "")
      return String;

   --  A time a minute or more from Now in the catalogue's own words, as
   --  Humanized_Time_Text writes it without humanize: today or yesterday and
   --  the clock time, the weekday within a week, the full date beyond it.
   --
   --  @param Value The time to show.
   --  @param Now The present.
   --  @param Locale The locale whose catalogue words and date forms it uses.
   --  @return Its text.
   function Catalogue_Relative_Text
     (Value  : Ada.Calendar.Time;
      Now    : Ada.Calendar.Time;
      Locale : String)
      return String;

   --  Local calendar days. A day is 23 or 25 hours long across a
   --  daylight-saving change, so neither of these steps by 86,400 seconds:
   --  each counts from the midnight that starts a local day.
   --
   --  @param Value A time.
   --  @return Midnight starting Value's local day.
   function Day_Start (Value : Ada.Calendar.Time) return Ada.Calendar.Time;

   --  Measure the signed distance between local calendar dates.
   --
   --  @param From A time.
   --  @param To A time.
   --  @return How many local calendar days To's day is after From's
   --    (negative when before): 0 the same day, 1 the next.
   function Days_Between (From, To : Ada.Calendar.Time) return Integer;

end Guikit.Display_Text;
