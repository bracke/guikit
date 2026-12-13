--  Which locale an application speaks, worked out from the process's
--  environment and the host, and how a locale name is spelled.
--
--  Three locales, each worked out once and remembered: the message locale
--  (LC_ALL, LC_MESSAGES, LANG, by POSIX's precedence, then the host's own
--  setting on Windows and macOS), the date locale and the number locale
--  (LC_ALL, LC_TIME or LC_NUMERIC, LANG -- a portable LANG such as C giving
--  way to the desktop's configured formats -- then the host's setting). Each
--  is "en" when nothing decides. Locale names are normalized to the catalogue
--  form (BCP 47 casing, hyphens, CLDR's aliases through i18n): de_DE.UTF-8 is
--  de-DE, sr_RS@latin is sr-Latn-RS.
--
--  Main-thread only: the memos are not guarded.
package Guikit.Locales is

   --  A catalogue locale tag from an operating-system locale name. The
   --  codeset goes; a glibc modifier naming a script (@latin, @cyrillic,
   --  @devanagari) becomes the script subtag after the language and
   --  @valencia the variant at the end (sr_RS@latin is sr-Latn-RS,
   --  ca_ES@valencia ca-ES-valencia); other modifiers go; the rest takes
   --  i18n's canonical form (de_DE is de-DE, iw is he).
   --
   --  @param Value Locale text such as da_DK.UTF-8.
   --  @return Normalized locale such as da-DK; en for an empty, C, POSIX,
   --    overlong (more than 64 characters) or malformed name.
   function Normalize_Locale (Value : String) return String;

   --  A locale tag as POSIX spells a locale, the inverse of
   --  Normalize_Locale: lang_COUNTRY@MODIFIER, as a Desktop Entry's locale
   --  postfix is written. A script glibc names by a modifier becomes it
   --  (Latn is latin, Cyrl cyrillic, Deva devanagari); any other script is
   --  left out, as entries name Chinese by country alone (zh-Hant-TW is
   --  zh_TW); the valencia variant goes back to its modifier.
   --
   --  @param Tag A canonical locale tag ("sr-Latn-RS", "de-AT", "fi").
   --  @return Its POSIX spelling ("sr_RS@latin", "de_AT", "fi").
   function Posix_Locale_Of (Tag : String) return String;

   --  The language subtag of a locale tag, in lower case.
   --
   --  @param Tag A locale tag ("de-AT", "pt_BR").
   --  @return Its language ("de", "pt").
   function Language_Of (Tag : String) return String;

   --  The message locale, worked out once.
   --
   --  @return The normalized locale; en when nothing decides.
   function System_Locale return String;

   --  The date and time locale, worked out once.
   --
   --  @return The normalized locale; en when nothing decides.
   function System_Time_Locale return String;

   --  The number locale, worked out once.
   --
   --  @return The normalized locale; en when nothing decides.
   function System_Number_Locale return String;

   --  Forget the remembered locales, so the next call reads LC_ALL,
   --  LC_MESSAGES, LC_TIME, LC_NUMERIC, LANG and the desktop's configuration
   --  under HOME again: for a caller that changed them (a test).
   procedure Reread_Locale_Environment;

   --  Whether the interface reads right to left: System_Locale is Arabic,
   --  Persian, Urdu, Hebrew, Yiddish or another locale i18n calls right to
   --  left. An application then draws its window mirrored.
   --
   --  @return True for a right-to-left interface locale.
   function Layout_Is_Right_To_Left return Boolean;

   --  Tell i18n where the application's own copy of its data is (its
   --  share/i18n). i18n otherwise looks beside the name the program was
   --  started by, which is a bare name when started through PATH and a
   --  symlink's folder when started through one. Call once, before any text
   --  is formatted; without the data numbers, sizes and dates fall back to
   --  plain forms. A folder that does not exist is left to i18n's own search.
   --
   --  @param Directory The data folder, or "" to leave i18n's search alone.
   procedure Locate_Locale_Data (Directory : String);

end Guikit.Locales;
