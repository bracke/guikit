with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Strings.Hash;

with Humanize.Catalogs;
with Messages.Arguments;
with Messages.Result;

with Guikit.Locales;

package body Guikit.Localization is
   use Ada.Strings.Unbounded;
   use type Messages.Result.Render_Status;
   use type Messages.Runtime.Load_Status;
   use type Messages.Runtime.Resolve_Status;

   package String_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Natural,
      Element_Type => Unbounded_String);

   --  Rendered text by effective locale and key. A render depends only on
   --  the catalogues loaded into Runtime, so Load_Locale empties it whenever
   --  it loads another; it is also emptied past Max_Cached_Texts, which bounds
   --  a caller that passes ever-new keys.
   package Argument_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Argument);

   package Text_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => String,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   Max_Cached_Texts : constant := 16_384;

   --  What Configure named.
   Catalogue_Path   : Unbounded_String;
   Shard_Directory  : Unbounded_String;
   Shard_Prefix     : Unbounded_String;
   Verbatim_Names   : Argument_Vectors.Vector;
   Report           : Trace_Procedure;

   Runtime         : aliased Messages.Runtime.Instance;
   Initialized     : Boolean := False;
   Available       : Boolean := False;
   Humanize_Loaded : Boolean := False;
   Loaded_Locales  : String_Vectors.Vector;
   Text_Cache      : Text_Maps.Map;

   procedure Trace (Message : String) is
   begin
      if Report /= null then
         Report (Message);
      end if;
   end Trace;

   --  Locale normalized, or the system locale for "".
   function Effective (Locale : String) return String is
     (if Locale'Length = 0 then Guikit.Locales.System_Locale else Guikit.Locales.Normalize_Locale (Locale));

   procedure Configure
     (Catalogue        : String;
      Locale_Directory : String := "";
      Prefix           : String := "";
      Names            : Argument_List := No_Arguments;
      Trace            : Trace_Procedure := null) is
   begin
      if Initialized then
         Messages.Runtime.Finalize (Runtime);
      end if;
      Catalogue_Path := To_Unbounded_String (Catalogue);
      Shard_Directory := To_Unbounded_String (Locale_Directory);
      Shard_Prefix := To_Unbounded_String (Prefix);
      Verbatim_Names.Clear;
      for Item of Names loop
         Verbatim_Names.Append (Item);
      end loop;
      Report := Trace;
      Initialized := False;
      Available := False;
      Humanize_Loaded := False;
      Loaded_Locales.Clear;
      Text_Cache.Clear;
   end Configure;

   --  Args holding the verbatim names with Arguments over them.
   procedure Set_Names
     (Args      : in out Messages.Arguments.Arguments;
      Arguments : Argument_List := No_Arguments) is
   begin
      for Item of Verbatim_Names loop
         Messages.Arguments.Set (Args, To_String (Item.Name), To_String (Item.Value));
      end loop;
      for Item of Arguments loop
         Messages.Arguments.Set (Args, To_String (Item.Name), To_String (Item.Value));
      end loop;
   end Set_Names;

   function Load_Locale_Shard
     (Item : in out Messages.Runtime.Runtime;
      Path : String)
      return Boolean
   is
      Shard : Messages.Runtime.Load_Result;
   begin
      --  Not Load: a strict load that fails leaves the whole runtime invalid.
      Messages.Runtime.Load_File (Item, Path, Shard);
      if Shard.Status /= Messages.Runtime.Loaded then
         Trace ("locale_catalog_skipped=" & Path & ",status=" & Shard.Status'Image);
         return False;
      end if;
      return True;
   end Load_Locale_Shard;

   --  The shard of a normalized locale, or "" when there are none.
   function Shard_Path (Locale : String) return String is
     (if Shard_Directory = "" then ""
      else To_String (Shard_Directory) & "/" & To_String (Shard_Prefix) & "-" & Locale & ".catalog");

   procedure Load_Locale (Locale : String) is
      Normalized : constant String := Guikit.Locales.Normalize_Locale (Locale);
      Path       : constant String := Shard_Path (Normalized);
   begin
      if not Available or else (for some Item of Loaded_Locales => To_String (Item) = Normalized) then
         return;
      end if;

      --  A shard not there is not loaded, and its texts fall back to the
      --  language's, as an unreadable one's do.
      if Path /= "" and then Ada.Directories.Exists (Path) then
         declare
            Loaded : constant Boolean := Load_Locale_Shard (Runtime, Path);
            pragma Unreferenced (Loaded);
         begin
            null;
         end;
      end if;
      --  humanize's phrases in this locale's language too, beside its
      --  defaults. A failed load leaves the runtime as it was: humanize keeps
      --  its default wording for the language.
      if Humanize_Loaded then
         declare
            Phrases : Messages.Runtime.Load_Result;
         begin
            Humanize.Catalogs.Load_Phrases (Runtime, Phrases, Normalized);
            if Phrases.Status /= Messages.Runtime.Loaded then
               Trace ("humanize_phrases_skipped=" & Normalized & ",status=" & Phrases.Status'Image);
            end if;
         end;
      end if;

      Loaded_Locales.Append (To_Unbounded_String (Normalized));
      --  The new catalogue may answer what an earlier render fell back on.
      Text_Cache.Clear;

      --  Then its parent, one subtag less (sr-Latn-RS, sr-Latn, sr), as the
      --  runtime falls back when it renders.
      for Index in reverse Normalized'Range loop
         if Normalized (Index) = '-' then
            Load_Locale (Normalized (Normalized'First .. Index - 1));
            exit;
         end if;
      end loop;
   end Load_Locale;

   procedure Ensure_Initialized is
   begin
      if not Initialized then
         Initialized := True;
         Messages.Runtime.Initialize (Runtime, To_String (Catalogue_Path));
         Available := Messages.Runtime.Is_Valid (Runtime);
         if Available then
            declare
               Result : Messages.Runtime.Load_Result;
            begin
               --  humanize's own messages, beside the application's in one
               --  runtime; Load_Locale adds each locale's phrases as it is
               --  first used. Without them humanize answers a non-Ok status,
               --  and the callers keep the application's wording.
               Humanize.Catalogs.Load_Defaults (Runtime, Result, Locale => "en");
               Humanize_Loaded := Result.Status = Messages.Runtime.Loaded;
            end;
         end if;
         Load_Locale (Guikit.Locales.System_Locale);
         Load_Locale (Guikit.Locales.System_Time_Locale);
         Load_Locale (Guikit.Locales.System_Number_Locale);
      end if;
   end Ensure_Initialized;

   --  Ready to render in Locale (normalized): the catalogues loaded.
   procedure Prepare (Locale : String) is
   begin
      Ensure_Initialized;
      Load_Locale (Locale);
   end Prepare;

   function Render_In
     (Item   : Messages.Runtime.Runtime;
      Key    : String;
      Locale : String;
      Args   : Messages.Arguments.Arguments)
      return String
   is
      Result : constant Messages.Result.Render_Result :=
        Messages.Runtime.Render (Item => Item, Locale => Locale, Key => Key, Arguments => Args);
   begin
      return (if Result.Status = Messages.Result.Success then Messages.Result.Output_Text (Result.Text) else Key);
   end Render_In;

   function Regional_Text
     (Item   : Messages.Runtime.Runtime;
      Key    : String;
      Locale : String;
      Args   : Messages.Arguments.Arguments)
      return String
   is
      Rendered : constant String := Render_In (Item, Key, Locale, Args);
   begin
      for Index in Locale'Range loop
         if Locale (Index) = '-' then
            declare
               Language : constant String := Guikit.Locales.Language_Of (Locale);
               Found    : constant Messages.Runtime.Resolve_Result := Messages.Runtime.Resolve (Item, Locale, Key);
               Resolver : constant String :=
                 Ada.Characters.Handling.To_Lower (Messages.Runtime.Resolved_Locale (Found));
            begin
               --  A catalogue more specific than the language's (the
               --  region's, or a script's in between) holds the key.
               if Found.Status = Messages.Runtime.Found
                 and then Resolver'Length > Language'Length
                 and then Resolver (Resolver'First .. Resolver'First + Language'Length) = Language & '-'
               then
                  return Rendered;
               end if;
               declare
                  Language_Rendered : constant String := Render_In (Item, Key, Language, Args);
               begin
                  --  The language has no message either: whatever the chain
                  --  gave (the default's), or Key.
                  return (if Language_Rendered = Key then Rendered else Language_Rendered);
               end;
            end;
         end if;
      end loop;
      return Rendered;
   end Regional_Text;

   function Regional_Text
     (Item   : Messages.Runtime.Runtime;
      Key    : String;
      Locale : String)
      return String
   is
      Args : Messages.Arguments.Arguments;
   begin
      Set_Names (Args);
      return Regional_Text (Item, Key, Locale, Args);
   end Regional_Text;

   function Text
     (Key    : String;
      Locale : String := "")
      return String
   is
      Locale_Tag : constant String := Effective (Locale);
      --  A locale is a short identifier (Normalize_Locale), never a NUL.
      Cache_Key  : constant String := Locale_Tag & ASCII.NUL & Key;
      Found      : constant Text_Maps.Cursor := Text_Cache.Find (Cache_Key);
   begin
      --  A hit was rendered after this locale was loaded and before any later
      --  load (which empties the cache), so it is what a render would give now.
      if Text_Maps.Has_Element (Found) then
         return Text_Maps.Element (Found);
      end if;
      Prepare (Locale_Tag);
      declare
         Rendered : constant String :=
           (if Available then Regional_Text (Runtime, Key, Locale_Tag) else Key);
      begin
         if Natural (Text_Cache.Length) >= Max_Cached_Texts then
            Text_Cache.Clear;
         end if;
         Text_Cache.Include (Cache_Key, Rendered);
         return Rendered;
      end;
   end Text;

   function Text
     (Key       : String;
      Arguments : Argument_List;
      Locale    : String := "")
      return String
   is
      Locale_Tag : constant String := Effective (Locale);
      Args       : Messages.Arguments.Arguments;
   begin
      Prepare (Locale_Tag);
      if not Available then
         return Key;
      end if;
      Set_Names (Args, Arguments);
      return Regional_Text (Runtime, Key, Locale_Tag, Args);
   end Text;

   function Text
     (Key    : String;
      Name   : String;
      Value  : String;
      Locale : String := "")
      return String is
     (Text (Key, Argument_List'[1 => Argument_Of (Name, Value)], Locale));

   function Label_Value
     (Label  : String;
      Value  : String;
      Locale : String := "")
      return String is
     (Text ("format.label_value", Argument_List'[Argument_Of ("label", Label), Argument_Of ("value", Value)], Locale));

   function Joined
     (Key    : String;
      First  : String;
      Second : String;
      Locale : String := "")
      return String is
     (Text (Key, Argument_List'[Argument_Of ("first", First), Argument_Of ("second", Second)], Locale));

   function Count_Text
     (Key    : String;
      Count  : Natural;
      Locale : String := "")
      return String
   is
      Locale_Tag : constant String := Effective (Locale);
   begin
      Prepare (Locale_Tag);
      if not Available then
         return "";
      end if;
      declare
         Found : constant Messages.Runtime.Resolve_Result := Messages.Runtime.Resolve (Runtime, Locale_Tag, Key);
      begin
         if Found.Status /= Messages.Runtime.Found
           or else Guikit.Locales.Language_Of (Messages.Runtime.Resolved_Locale (Found))
                     /= Guikit.Locales.Language_Of (Locale_Tag)
         then
            return "";
         end if;
      end;
      declare
         Args   : Messages.Arguments.Arguments;
         Result : Messages.Result.Render_Result;
      begin
         Set_Names (Args);
         Messages.Arguments.Set_Integer (Args, "count", Long_Long_Integer (Count));
         Result := Messages.Runtime.Render (Runtime, Locale_Tag, Key, Args);
         return (if Result.Status = Messages.Result.Success then Messages.Result.Output_Text (Result.Text) else "");
      end;
   end Count_Text;

   function Humanize_Context (Locale : String := "") return Humanize.Contexts.Context is
      Locale_Tag : constant String := Effective (Locale);
   begin
      Prepare (Locale_Tag);
      return Humanize.Contexts.Create (Runtime'Access, Locale_Tag);
   end Humanize_Context;

   function Humanize_Available return Boolean is
   begin
      Ensure_Initialized;
      return Humanize_Loaded;
   end Humanize_Available;

end Guikit.Localization;
