with Ada.Strings.Unbounded;

with Humanize.Contexts;
with Messages.Runtime;

package Guikit.Localization is
   --  An application's user-visible text from its message catalogues, in the
   --  locale the process speaks (Guikit.Locales), with humanize's phrases in the
   --  same runtime so sizes, times and counts read in CLDR's wording.
   --
   --  The application names its catalogues once (Configure): a base catalogue,
   --  holding at least the default English messages, and optionally a folder of
   --  locale shards, <Prefix>-<locale>.catalog, each loaded the first time its
   --  locale is used, together with its parents (sr-Latn-RS, then sr-Latn, then
   --  sr). An application with one catalogue and no shards configures the base
   --  alone. A regional message wins over its language's, the language's over
   --  the default English one, and a key no catalogue holds is shown as the key.
   --  Which catalogue holds the key decides, never what the text says: a
   --  regional value equal to the English one is still the region's own.
   --
   --  The wording is the application's: guikit brings the rules, the catalogues
   --  bring every text. Rendered texts are cached by locale and key, so asking
   --  for a label on every frame is cheap. Main-thread only, like the rest of an
   --  interface: a task must not call Text.

   --  A named value a message pattern fills in: {Name} in the pattern.
   --
   --  @field Name Placeholder name without braces.
   --  @field Value Substitution text.
   type Argument is record
      Name  : Ada.Strings.Unbounded.Unbounded_String;
      Value : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   --  Named substitutions for one translated message.
   type Argument_List is array (Positive range <>) of Argument;

   --  Bind a message placeholder to its replacement text.
   --
   --  @param Name The placeholder's name.
   --  @param Value Its value.
   --  @return The argument filling {Name} with Value.
   function Argument_Of (Name : String; Value : String) return Argument is
     ((Ada.Strings.Unbounded.To_Unbounded_String (Name), Ada.Strings.Unbounded.To_Unbounded_String (Value)));

   --  Empty substitution list for messages without placeholders.
   No_Arguments : constant Argument_List (1 .. 0) := [others => <>];

   --  Where a skipped catalogue is reported: an application's own
   --  diagnostics log. Null reports nothing.
   --
   --  @param Message Diagnostic describing the skipped catalogue.
   type Trace_Procedure is access procedure (Message : String);

   --  Name the application's catalogues. Call before the first Text (an
   --  application does so as it starts, or as its own localization package
   --  is elaborated); calling again drops the catalogues loaded so far and
   --  starts over with the new ones.
   --
   --  @param Catalogue The base catalogue's path, with the default (English)
   --    messages. A catalogue that does not load leaves every Text its key.
   --  @param Locale_Directory The folder holding the locale shards, or "" for
   --    an application with the base catalogue only.
   --  @param Prefix The shards' file-name prefix: Prefix-de-AT.catalog.
   --  @param Names Names every message may use as placeholders and that no
   --    language translates -- the application's own name, a brand --
   --    filled in wherever a message names them; arguments a caller passes
   --    win over them.
   --  @param Trace Where a shard that does not load is reported, or null.
   procedure Configure
     (Catalogue        : String;
      Locale_Directory : String := "";
      Prefix           : String := "";
      Names            : Argument_List := No_Arguments;
      Trace            : Trace_Procedure := null);

   --  The localized text for Key.
   --
   --  @param Key Stable localization key.
   --  @param Locale Requested locale identifier, or empty to use
   --    Guikit.Locales.System_Locale.
   --  @return Localized text when known, otherwise Key.
   function Text
     (Key    : String;
      Locale : String := "")
      return String;

   --  Key's message pattern with Arguments filled in, in Locale's wording
   --  and punctuation. A locale without the message takes its language's,
   --  then the default's.
   --
   --  @param Key Stable localization key of a message pattern.
   --  @param Arguments The values its placeholders name.
   --  @param Locale Requested locale identifier, or empty for the system locale.
   --  @return The rendered message, or Key when it cannot be rendered.
   function Text
     (Key       : String;
      Arguments : Argument_List;
      Locale    : String := "")
      return String;

   --  Text (Key, Arguments) for a pattern with one placeholder.
   --
   --  @param Key Stable localization key of a message pattern.
   --  @param Name The placeholder's name: {Name} in the pattern.
   --  @param Value Its value.
   --  @param Locale Requested locale identifier, or empty for the system locale.
   --  @return The rendered message, or Key when it cannot be rendered.
   function Text
     (Key    : String;
      Name   : String;
      Value  : String;
      Locale : String := "")
      return String;

   --  "Label: Value" in the locale's punctuation ("Label : Value" in French),
   --  from the catalogue's format.label_value pattern ({label}, {value}).
   --
   --  @param Label The label, already localized.
   --  @param Value Its value.
   --  @param Locale Requested locale identifier, or empty for the system locale.
   --  @return The pair as the locale writes it.
   function Label_Value
     (Label  : String;
      Value  : String;
      Locale : String := "")
      return String;

   --  First and Second joined by Key's pattern ({first}, {second}): a
   --  separator inside a pattern keeps its spaces, which a bare separator
   --  value at a line's end would lose to the catalogue's trimming.
   --
   --  @param Key Stable localization key of a two-part join pattern.
   --  @param First The leading part.
   --  @param Second The trailing part.
   --  @param Locale Requested locale identifier, or empty for the system locale.
   --  @return The two parts as the locale joins them.
   function Joined
     (Key    : String;
      First  : String;
      Second : String;
      Locale : String := "")
      return String;

   --  Key's message rendered with Count as its plural operand ({count}) --
   --  or "" when neither Locale nor its language has the message, so that a
   --  caller keeps its own wording rather than borrow another language's.
   --
   --  @param Key Catalogue key of a plural message over a "count" argument.
   --  @param Count The count.
   --  @param Locale Locale identifier, or "" for the system locale.
   --  @return The rendered message, or "" as described above.
   function Count_Text
     (Key    : String;
      Count  : Natural;
      Locale : String := "")
      return String;

   --  A humanize context for Locale over the same message runtime as Text:
   --  humanize's catalogue is loaded into it, so sizes, times and counts
   --  read in CLDR's wording for every locale.
   --
   --  @param Locale Locale identifier, or "" for the system locale.
   --  @return A context over the application's message runtime.
   function Humanize_Context (Locale : String := "") return Humanize.Contexts.Context;

   --  Whether humanize's catalogue loaded beside the application's own;
   --  without it a caller keeps the application's wording.
   --
   --  @return True when humanize's catalogue is loaded.
   function Humanize_Available return Boolean;

   --  Text's rule over a runtime the caller holds, for a locale already
   --  normalized whose catalogues are loaded: the regional message, else its
   --  language's, else the default's, else Key. For an application that
   --  checks its own catalogues (a test writing them).
   --
   --  @param Item The runtime holding the catalogues.
   --  @param Key The message key.
   --  @param Locale The normalized locale.
   --  @return The rendered text, or Key.
   function Regional_Text
     (Item   : Messages.Runtime.Runtime;
      Key    : String;
      Locale : String)
      return String;

   --  Add the locale catalogue shard at Path to Item without risking it: one
   --  that does not load -- malformed, or repeating a key already loaded --
   --  is skipped and reported (Configure's Trace), and Item stays as it was,
   --  rather than one bad shard making every text render as its raw key.
   --
   --  @param Item The runtime, already holding the base catalogue.
   --  @param Path The locale catalogue to add.
   --  @return True when the shard was loaded.
   function Load_Locale_Shard
     (Item : in out Messages.Runtime.Runtime;
      Path : String)
      return Boolean;

end Guikit.Localization;
