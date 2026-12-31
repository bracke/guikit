with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Fixed;

with GNAT.OS_Lib;

with Textrender.Fonts;
with Textrender.Font_Faces;

with Guikit.Errors;

package body Guikit.Fonts is

   use Ada.Strings.Unbounded;
   use type Ada.Directories.File_Kind;
   use type Textrender.Fonts.Glyph_Lookup_Result;
   use type Textrender.Fonts.Load_Result;

   Unit_Name : constant String := "Guikit.Fonts";

   Max_Discovered_Fonts     : constant Natural := 256;
   Max_Search_Depth         : constant Natural := 4;
   Max_Scanned_Font_Entries : constant Natural := 100_000;

   --  Where a known font lives: a whole path, or a file name looked for in
   --  each of the host's font folders (Windows' Fonts folder is wherever
   --  Windows is, and a font installed for one user lives in their profile).
   type Location_Kind is (Absolute, In_Font_Folders);

   --  Text_Fallback is the font's rank in the text part of the fallback chain
   --  (0: not in it). Primary says whether it may be the monospace primary.
   type Known_Font is record
      Path          : Unbounded_String;
      Where         : Location_Kind;
      Primary       : Boolean;
      Text_Fallback : Natural;
      --  The letter a face for one script must draw to be listed; 0 asks for
      --  the ASCII sample Is_Loadable_Font asks for.
      Sample        : Natural := 0;
   end record;

   function At_Path (Path : String; Primary : Boolean; Text_Fallback : Natural := 0; Sample : Natural := 0)
                     return Known_Font is
     ((Path          => To_Unbounded_String (Path),
       Where         => Absolute,
       Primary       => Primary,
       Text_Fallback => Text_Fallback,
       Sample        => Sample));

   function Named (Name : String; Primary : Boolean; Text_Fallback : Natural := 0; Sample : Natural := 0)
                   return Known_Font is
     ((Path          => To_Unbounded_String (Name),
       Where         => In_Font_Folders,
       Primary       => Primary,
       Text_Fallback => Text_Fallback,
       Sample        => Sample));

   --  Every known font, once. In primary order: the first that loads is the
   --  primary, so the monospace faces lead and the broad proportional ones
   --  only stand in on a system without any of them. The text fallbacks, by
   --  rank: DejaVu Sans Mono for monospace symbols (stars, arrows, box
   --  drawing), DejaVu Sans for broad proportional symbol coverage, VL Gothic
   --  for CJK ideographs and kana, Noto Sans for broad
   --  international Latin, the Windows/macOS system faces for hosts without
   --  those, and last Noto Sans Hebrew and Arabic for the letters the faces
   --  before them lack, as some of Urdu's (Guikit.Bidi still shapes Arabic
   --  through the presentation forms where a face has those), then the Noto
   --  Sans faces of the Indic scripts from Devanagari to Malayalam and of
   --  Sinhala, Thai, Lao, Tibetan (Noto Serif), Myanmar, Khmer, Mongolian,
   --  the scripts of Indonesia and the Philippines, Syriac and N'Ko, the
   --  Korean faces (Nanum Gothic, Un Dotum, Droid Sans Fallback, Noto Sans
   --  CJK, Apple SD Gothic Neo, Malgun Gothic) after the CJK ones, so they
   --  answer for Hangul and leave ideographs and kana to VL Gothic, Noto Sans'
   --  faces of Ethiopic, Cherokee, further symbols and mathematical letters,
   --  and Windows'
   --  Nirmala UI, Leelawadee UI, Myanmar Text, Microsoft Himalaya, Mongolian
   --  Baiti, Javanese Text and Estrangelo Edessa for those. A
   --  missing font is simply skipped.
   Known_Fonts : constant array (Positive range <>) of Known_Font :=
     [At_Path ("/usr/share/fonts/truetype/noto/NotoSansMono-Regular.ttf", Primary => True),
      At_Path ("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", Primary => True, Text_Fallback => 1),
      At_Path ("/usr/share/fonts/truetype/noto/NotoMono-Regular.ttf", Primary => True),
      At_Path ("/usr/share/fonts/noto/NotoSansMono-Regular.ttf", Primary => True),
      At_Path ("/usr/share/fonts/TTF/DejaVuSansMono.ttf", Primary => True, Text_Fallback => 2),
      At_Path ("/usr/share/fonts/truetype/vlgothic/VL-Gothic-Regular.ttf", Primary => True, Text_Fallback => 5),
      At_Path ("/usr/share/fonts/truetype/vlgothic/VL-PGothic-Regular.ttf", Primary => True, Text_Fallback => 6),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf", Primary => True, Text_Fallback => 7),
      At_Path ("/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf", Primary => True),
      At_Path ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", Primary => True, Text_Fallback => 3),
      At_Path ("/usr/share/fonts/TTF/DejaVuSans.ttf", Primary => True, Text_Fallback => 4),
      At_Path ("/usr/share/fonts/truetype/freefont/FreeSans.ttf", Primary => True),
      At_Path ("/usr/share/fonts/truetype/fonts-japanese-gothic.ttf", Primary => True),
      At_Path ("/System/Library/Fonts/Supplemental/Arial.ttf", Primary => False, Text_Fallback => 10),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansHebrew-Regular.ttf", False, 11, 16#5D0#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansArabicUI-Regular.ttf", False, 12, 16#627#),
      At_Path ("/usr/share/fonts/noto/NotoSansArabic-Regular.ttf", False, 12, 16#627#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansDevanagari-Regular.ttf", False, 13, 16#915#),
      At_Path ("/usr/share/fonts/noto/NotoSansDevanagari-Regular.ttf", False, 13, 16#915#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansBengali-Regular.ttf", False, 13, 16#995#),
      At_Path ("/usr/share/fonts/noto/NotoSansBengali-Regular.ttf", False, 13, 16#995#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansGurmukhi-Regular.ttf", False, 13, 16#A15#),
      At_Path ("/usr/share/fonts/noto/NotoSansGurmukhi-Regular.ttf", False, 13, 16#A15#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansGujarati-Regular.ttf", False, 13, 16#A95#),
      At_Path ("/usr/share/fonts/noto/NotoSansGujarati-Regular.ttf", False, 13, 16#A95#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansOriya-Regular.ttf", False, 13, 16#B15#),
      At_Path ("/usr/share/fonts/noto/NotoSansOriya-Regular.ttf", False, 13, 16#B15#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansTamil-Regular.ttf", False, 13, 16#B95#),
      At_Path ("/usr/share/fonts/noto/NotoSansTamil-Regular.ttf", False, 13, 16#B95#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansTelugu-Regular.ttf", False, 13, 16#C15#),
      At_Path ("/usr/share/fonts/noto/NotoSansTelugu-Regular.ttf", False, 13, 16#C15#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansKannada-Regular.ttf", False, 13, 16#C95#),
      At_Path ("/usr/share/fonts/noto/NotoSansKannada-Regular.ttf", False, 13, 16#C95#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansMalayalam-Regular.ttf", False, 13, 16#D15#),
      At_Path ("/usr/share/fonts/noto/NotoSansMalayalam-Regular.ttf", False, 13, 16#D15#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansSinhala-Regular.ttf", False, 13, 16#D9A#),
      At_Path ("/usr/share/fonts/noto/NotoSansSinhala-Regular.ttf", False, 13, 16#D9A#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansThai-Regular.ttf", False, 13, 16#E01#),
      At_Path ("/usr/share/fonts/noto/NotoSansThai-Regular.ttf", False, 13, 16#E01#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansLao-Regular.ttf", False, 13, 16#E81#),
      At_Path ("/usr/share/fonts/noto/NotoSansLao-Regular.ttf", False, 13, 16#E81#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSerifTibetan-Regular.ttf", False, 13, 16#F40#),
      At_Path ("/usr/share/fonts/noto/NotoSerifTibetan-Regular.ttf", False, 13, 16#F40#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansMyanmar-Regular.ttf", False, 13, 16#1000#),
      At_Path ("/usr/share/fonts/noto/NotoSansMyanmar-Regular.ttf", False, 13, 16#1000#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansKhmer-Regular.ttf", False, 13, 16#1780#),
      At_Path ("/usr/share/fonts/noto/NotoSansKhmer-Regular.ttf", False, 13, 16#1780#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansMongolian-Regular.ttf", False, 13, 16#1820#),
      At_Path ("/usr/share/fonts/noto/NotoSansMongolian-Regular.ttf", False, 13, 16#1820#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansLimbu-Regular.ttf", False, 13, 16#1900#),
      At_Path ("/usr/share/fonts/noto/NotoSansLimbu-Regular.ttf", False, 13, 16#1900#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansBuginese-Regular.ttf", False, 13, 16#1A00#),
      At_Path ("/usr/share/fonts/noto/NotoSansBuginese-Regular.ttf", False, 13, 16#1A00#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansTaiTham-Regular.ttf", False, 13, 16#1A20#),
      At_Path ("/usr/share/fonts/noto/NotoSansTaiTham-Regular.ttf", False, 13, 16#1A20#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansBalinese-Regular.ttf", False, 13, 16#1B13#),
      At_Path ("/usr/share/fonts/noto/NotoSansBalinese-Regular.ttf", False, 13, 16#1B13#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansSundanese-Regular.ttf", False, 13, 16#1B8A#),
      At_Path ("/usr/share/fonts/noto/NotoSansSundanese-Regular.ttf", False, 13, 16#1B8A#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansBatak-Regular.ttf", False, 13, 16#1BC0#),
      At_Path ("/usr/share/fonts/noto/NotoSansBatak-Regular.ttf", False, 13, 16#1BC0#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansLepcha-Regular.ttf", False, 13, 16#1C00#),
      At_Path ("/usr/share/fonts/noto/NotoSansLepcha-Regular.ttf", False, 13, 16#1C00#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansJavanese-Regular.ttf", False, 13, 16#A98F#),
      At_Path ("/usr/share/fonts/noto/NotoSansJavanese-Regular.ttf", False, 13, 16#A98F#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansCham-Regular.ttf", False, 13, 16#AA00#),
      At_Path ("/usr/share/fonts/noto/NotoSansCham-Regular.ttf", False, 13, 16#AA00#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansSyriac-Regular.ttf", False, 13, 16#712#),
      At_Path ("/usr/share/fonts/noto/NotoSansSyriac-Regular.ttf", False, 13, 16#712#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansNKo-Regular.ttf", False, 13, 16#7CA#),
      At_Path ("/usr/share/fonts/noto/NotoSansNKo-Regular.ttf", False, 13, 16#7CA#),
      At_Path ("/usr/share/fonts/truetype/nanum/NanumGothic.ttf", False, 13, 16#AC00#),
      At_Path ("/usr/share/fonts/truetype/unfonts-core/UnDotum.ttf", False, 13, 16#AC00#),
      At_Path ("/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf", False, 13, 16#AC00#),
      --  Noto CJK's Korean face, the second of the collection.
      At_Path ("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc#1", False, 13, 16#AC00#),
      At_Path ("/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc#1", False, 13, 16#AC00#),
      At_Path ("/System/Library/Fonts/AppleSDGothicNeo.ttc", False, 13, 16#AC00#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansEthiopic-Regular.ttf", False, 13, 16#1208#),
      At_Path ("/usr/share/fonts/noto/NotoSansEthiopic-Regular.ttf", False, 13, 16#1208#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansCherokee-Regular.ttf", False, 13, 16#13A0#),
      At_Path ("/usr/share/fonts/noto/NotoSansCherokee-Regular.ttf", False, 13, 16#13A0#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansSymbols2-Regular.ttf", False, 13, 16#2400#),
      At_Path ("/usr/share/fonts/noto/NotoSansSymbols2-Regular.ttf", False, 13, 16#2400#),
      At_Path ("/usr/share/fonts/truetype/noto/NotoSansMath-Regular.ttf", False, 13, 16#1D504#),
      At_Path ("/usr/share/fonts/noto/NotoSansMath-Regular.ttf", False, 13, 16#1D504#),
      Named ("consola.ttf", Primary => True),
      Named ("Monaco.ttf", Primary => True),
      Named ("malgun.ttf", Primary => True, Text_Fallback => 13, Sample => 16#AC00#),
      Named ("seguiemj.ttf", Primary => True),
      Named ("segoeui.ttf", Primary => True, Text_Fallback => 8),
      Named ("arial.ttf", Primary => True, Text_Fallback => 9),
      Named ("Nirmala.ttf", Primary => False, Text_Fallback => 14),
      Named ("Nirmala.ttc", Primary => False, Text_Fallback => 14),
      Named ("LeelawUI.ttf", Primary => False, Text_Fallback => 14),
      Named ("mmrtext.ttf", Primary => False, Text_Fallback => 14),
      Named ("himalaya.ttf", Primary => False, Text_Fallback => 14),
      Named ("monbaiti.ttf", Primary => False, Text_Fallback => 14),
      Named ("javatext.ttf", Primary => False, Text_Fallback => 14),
      Named ("estre.ttf", Primary => False, Text_Fallback => 14)];

   Last_Text_Fallback : constant Natural := 14;

   --  The last Default_Font_Path answer and what it depended on (the override
   --  and the folders), shared by every task that asks. Only a found font is
   --  kept: "no font" is looked for again next time, since one may have been
   --  installed since.
   protected Default_Cache is
      --  The cached path for Key, or the null string when none is cached.
      function Lookup (Key : Unbounded_String) return Unbounded_String;
      --  Remember Path as the answer for Key; an empty Path is not kept.
      procedure Store (Key : Unbounded_String; Path : Unbounded_String);
   private
      Cached_Key  : Unbounded_String;
      Cached_Path : Unbounded_String;
   end Default_Cache;

   protected body Default_Cache is
      function Lookup (Key : Unbounded_String) return Unbounded_String is
      begin
         if Length (Cached_Path) > 0 and then Cached_Key = Key then
            return Cached_Path;
         end if;
         return Null_Unbounded_String;
      end Lookup;

      procedure Store (Key : Unbounded_String; Path : Unbounded_String) is
      begin
         if Length (Path) > 0 then
            Cached_Key := Key;
            Cached_Path := Path;
         end if;
      end Store;
   end Default_Cache;

   --  ASCII-only lowering: the suffixes and names compared are ASCII, and
   --  bytes of a multi-byte UTF-8 name pass through untouched.
   function To_Lower (Text : String) return String is
      Result : String := Text;
   begin
      for Char of Result loop
         if Char in 'A' .. 'Z' then
            Char := Ada.Characters.Handling.To_Lower (Char);
         end if;
      end loop;
      return Result;
   end To_Lower;

   function Has_Suffix
     (Text   : String;
      Suffix : String)
      return Boolean is
     (Text'Length >= Suffix'Length
      and then Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix);

   --  Folder and Name joined with the folder's own separator.
   function Join (Folder : String; Name : String) return String is
   begin
      if Folder = "" then
         return Name;
      elsif Folder (Folder'Last) in '/' | '\' then
         return Folder & Name;
      elsif Ada.Strings.Fixed.Index (Folder, "\") > 0 and then Ada.Strings.Fixed.Index (Folder, "/") = 0 then
         return Folder & '\' & Name;
      end if;
      return Folder & '/' & Name;
   end Join;

   --  The part of Path after its last separator.
   function Simple_Name (Path : String) return String is
   begin
      for Index in reverse Path'Range loop
         if Path (Index) in '/' | '\' then
            return Path (Index + 1 .. Path'Last);
         end if;
      end loop;
      return Path;
   end Simple_Name;

   function Is_Ordinary_File (Path : String) return Boolean is
   begin
      return Path /= ""
        and then Ada.Directories.Exists (Path)
        and then Ada.Directories.Kind (Path) = Ada.Directories.Ordinary_File;
   exception
      when Swallowed : others =>
         Guikit.Errors.Note (Swallowed, Unit_Name);
         return False;
   end Is_Ordinary_File;

   function Is_Directory (Path : String) return Boolean is
   begin
      return Path /= ""
        and then Ada.Directories.Exists (Path)
        and then Ada.Directories.Kind (Path) = Ada.Directories.Directory;
   exception
      when Swallowed : others =>
         Guikit.Errors.Note (Swallowed, Unit_Name);
         return False;
   end Is_Directory;

   function Is_Font_File (Path : String) return Boolean is
      Lower : constant String := To_Lower (Path);
   begin
      return Has_Suffix (Lower, ".ttf") or else Has_Suffix (Lower, ".otf");
   end Is_Font_File;

   function Is_Collection_File (Path : String) return Boolean is
      Lower : constant String := To_Lower (Path);
   begin
      return Has_Suffix (Lower, ".ttc") or else Has_Suffix (Lower, ".otc");
   end Is_Collection_File;

   function Is_Known_Unsupported_Renderer_Font (Path : String) return Boolean is
      --  Match the file's simple name, not the whole path, so a font merely
      --  living in a directory whose name contains one of these substrings
      --  (e.g. ".../liberation/SomeOtherFont.ttf", or an explicit override
      --  under such a directory) is not wrongly blocked.
      Lower : constant String := To_Lower (Simple_Name (Path));
   begin
      --  Noto Color Emoji was on this list because the renderer could not read
      --  it: it carries no outlines at all, and loading a font without them
      --  failed outright. It can be read now -- the pictures inside it are
      --  decoded and drawn as colour glyphs -- so the exclusion has become the
      --  only thing keeping emoji off the screen.
      --  Liberation was refused too, without a reason given; it draws as
      --  FreeType draws it now, so it is not.
      --  Droid Sans Fallback was refused too; it draws (its Hangul is the
      --  Korean face of a Linux host that has no other), so it is not.
      return Ada.Strings.Fixed.Index (Lower, "unifont.ttf") > 0;
   end Is_Known_Unsupported_Renderer_Font;

   procedure Append_Unique
     (Paths : in out Path_List;
      Path  : String) is
   begin
      if Path = "" then
         return;
      end if;
      for Existing of Paths loop
         if Existing = Path then
            return;
         end if;
      end loop;
      Paths.Append (Path);
   end Append_Unique;

   --  Every place Font may be: its path, or its file name in each folder.
   function Locations (Font : Known_Font; Font_Directories : Path_List) return Path_List is
      Result : Path_List;
   begin
      case Font.Where is
         when Absolute =>
            Result.Append (To_String (Font.Path));
         when In_Font_Folders =>
            for Folder of Font_Directories loop
               Result.Append (Join (Folder, To_String (Font.Path)));
            end loop;
      end case;
      return Result;
   end Locations;

   function Default_Font_Directories return Path_List is
      Result : Path_List;

      function Variable (Name : String) return String is
        (if Ada.Environment_Variables.Exists (Name) then Ada.Environment_Variables.Value (Name) else "");

      Home      : constant String := Variable ("HOME");
      Data_Home : constant String := Variable ("XDG_DATA_HOME");
      Windows   : constant String :=
        (if Variable ("WINDIR") /= "" then Variable ("WINDIR") else Variable ("SystemRoot"));
      Local     : constant String := Variable ("LOCALAPPDATA");

      procedure Place (Folder : String) is
      begin
         if Is_Directory (Folder) then
            Append_Unique (Result, Folder);
         end if;
      end Place;
   begin
      if Windows /= "" then
         Place (Join (Windows, "Fonts"));
      end if;
      if Local /= "" then
         Place (Join (Local, "Microsoft\Windows\Fonts"));
      end if;
      Place ("/System/Library/Fonts");
      Place ("/Library/Fonts");
      if Home /= "" then
         Place (Home & "/Library/Fonts");
      end if;
      Place ("/usr/share/fonts");
      Place ("/usr/local/share/fonts");
      if Data_Home /= "" and then Data_Home (Data_Home'First) = '/' then
         Place (Data_Home & "/fonts");
      elsif Home /= "" then
         Place (Home & "/.local/share/fonts");
      end if;
      if Home /= "" then
         Place (Home & "/.fonts");
      end if;
      return Result;
   exception
      when Swallowed : others =>
         Guikit.Errors.Note (Swallowed, Unit_Name);
         return Result;
   end Default_Font_Directories;

   procedure Scan_Font_Directory
     (Paths   : in out Path_List;
      Root    : String;
      Depth   : Natural;
      Scanned : in out Natural;
      Limit   : Natural := Max_Discovered_Fonts;
      Collections : Boolean := False)
   is
      Search : Ada.Directories.Search_Type;
      Item   : Ada.Directories.Directory_Entry_Type;
      Names  : Path_List;
   begin
      if Natural (Paths.Length) >= Limit
        or else Scanned >= Max_Scanned_Font_Entries
        or else Depth > Max_Search_Depth
        or else not Is_Directory (Root)
      then
         return;
      end if;

      --  Listed first and visited after, so the search is closed before any
      --  recursion opens another. The listing stops at the scan budget, so
      --  a huge folder is not read in whole only to be cut short below.
      Ada.Directories.Start_Search
        (Search, Root, "",
         [Ada.Directories.Directory | Ada.Directories.Ordinary_File => True, others => False]);
      while Ada.Directories.More_Entries (Search) loop
         exit when Scanned + Natural (Names.Length) >= Max_Scanned_Font_Entries;
         Ada.Directories.Get_Next_Entry (Search, Item);
         declare
            Name : constant String := Ada.Directories.Simple_Name (Item);
         begin
            if Name /= "." and then Name /= ".." then
               Names.Append (Name);
            end if;
         end;
      end loop;
      Ada.Directories.End_Search (Search);

      for Name of Names loop
         exit when Natural (Paths.Length) >= Limit or else Scanned >= Max_Scanned_Font_Entries;
         Scanned := Scanned + 1;
         declare
            Full : constant String := Join (Root, Name);
         begin
            if Is_Directory (Full) then
               --  A linked folder is not followed: it can loop back on itself.
               --  (On Windows this reports no links; the depth bound still
               --  ends any loop.)
               if not GNAT.OS_Lib.Is_Symbolic_Link (Full) then
                  Scan_Font_Directory (Paths, Full, Depth + 1, Scanned, Limit, Collections);
               end if;
            elsif (Is_Font_File (Full) or else (Collections and then Is_Collection_File (Full)))
              and then not Is_Known_Unsupported_Renderer_Font (Full)
            then
               Append_Unique (Paths, Full);
            end if;
         end;
      end loop;
   exception
      when Failure : others =>
         Guikit.Errors.Note (Failure, Unit_Name);
   end Scan_Font_Directory;

   --  The known primary candidates, then every font the folder scan finds, in
   --  name order.
   function Candidate_Fonts (Font_Directories : Path_List) return Path_List is
      Paths      : Path_List;
      Discovered : Path_List;
      Scanned    : Natural := 0;
      package Sorting is new Guikit.Text.Font_Path_Vectors.Generic_Sorting;
   begin
      for Font of Known_Fonts loop
         if Font.Primary then
            for Path of Locations (Font, Font_Directories) loop
               if Is_Font_File (Path) and then not Is_Known_Unsupported_Renderer_Font (Path) then
                  Append_Unique (Paths, Path);
               end if;
            end loop;
         end if;
      end loop;

      for Root of Font_Directories loop
         Scan_Font_Directory (Discovered, Root, 0, Scanned);
         exit when Scanned >= Max_Scanned_Font_Entries;
      end loop;

      Sorting.Sort (Discovered);
      for Path of Discovered loop
         Append_Unique (Paths, Path);
      end loop;

      return Paths;
   end Candidate_Fonts;

   --  Is_Loadable_Font, but for a face of one script when Sample is not 0:
   --  one that draws Sample rather than the ASCII sample.
   function Loads (Path : String; Sample : Natural) return Boolean;

   function Is_Loadable_Font (Path : String) return Boolean is (Loads (Path, 0));

   function Loads (Path : String; Sample : Natural) return Boolean is
      Font : Textrender.Fonts.Font;

      function Has_Drawable_Glyph
        (Codepoint : Textrender.Fonts.Codepoint)
         return Boolean
      is
         Glyph : Textrender.Fonts.Glyph_Info;
      begin
         return Textrender.Fonts.Lookup_Glyph (Font, Codepoint, Glyph) = Textrender.Fonts.Glyph_Found
           and then not Glyph.Is_Empty;
      end Has_Drawable_Glyph;

      function Has_Drawable_ASCII_Sample return Boolean is
         Sample : constant String := "files/tmp-09.txt";
      begin
         for Char of Sample loop
            if not Has_Drawable_Glyph (Textrender.Fonts.Codepoint (Character'Pos (Char))) then
               return False;
            end if;
         end loop;

         return True;
      end Has_Drawable_ASCII_Sample;
   begin
      --  Path may name a face of a collection, File#N.
      if not Is_Ordinary_File (Textrender.Fonts.Face_File (Path)) then
         return False;
      elsif Is_Known_Unsupported_Renderer_Font (Textrender.Fonts.Face_File (Path)) then
         return False;
      end if;

      if Textrender.Fonts.Load (Font, Path) /= Textrender.Fonts.Loaded then
         Textrender.Fonts.Reset (Font);
         return False;
      end if;

      --  A colour font is judged on different evidence. The ASCII sample below
      --  asks whether outlines can be drawn for ordinary text, and a colour
      --  emoji font cannot: a bitmap font has no outlines at all, and a layered
      --  one has plenty but none for 'f' or '0'. Either way every lookup in that
      --  sample fails however sound the font is, so what counts instead is
      --  whether it has the colour glyphs it exists for.
      if Textrender.Fonts.Is_Bitmap_Only (Font)
        or else Textrender.Fonts.Has_Colour_Layers (Font)
      then
         declare
            Usable : constant Boolean :=
              Textrender.Fonts.Has_Colour_Bitmaps (Font)
              or else Textrender.Fonts.Has_Colour_Layers (Font);
         begin
            Textrender.Fonts.Reset (Font);
            return Usable;
         end;
      end if;

      if (if Sample /= 0 then not Has_Drawable_Glyph (Textrender.Fonts.Codepoint (Sample))
          else not Has_Drawable_ASCII_Sample
            or else not Has_Drawable_Glyph (Textrender.Fonts.Codepoint (Character'Pos ('?'))))
      then
         Textrender.Fonts.Reset (Font);
         return False;
      end if;
      Textrender.Fonts.Reset (Font);
      return True;
   exception
      when Swallowed : others =>
         Guikit.Errors.Note (Swallowed, Unit_Name);
         Textrender.Fonts.Reset (Font);
         return False;
   end Loads;

   --  How many of a sample of scripts' letters (Latin accents, Cyrillic,
   --  Greek, Hebrew, Arabic, Devanagari, kana, Hangul, Han) the font draws;
   --  -1 when it cannot be used at all.
   function Glyph_Coverage_Score (Path : String) return Integer is
      type Codepoint_Array is array (Positive range <>) of Textrender.Fonts.Codepoint;

      Probe_Codepoints : constant Codepoint_Array :=
        [16#00E5#,
         16#00E6#,
         16#00E9#,
         16#00F8#,
         16#00FC#,
         16#0142#,
         16#00F1#,
         16#0416#,
         16#0439#,
         16#03A9#,
         16#05D0#,
         16#0627#,
         16#0905#,
         16#3042#,
         16#AC00#,
         16#6587#,
         16#4EF6#];
      Score : Integer := 0;
      Font  : Textrender.Fonts.Font;
      Glyph : Textrender.Fonts.Glyph_Info;
   begin
      if not Is_Loadable_Font (Path) then
         return -1;
      end if;

      if Textrender.Fonts.Load (Font, Path) /= Textrender.Fonts.Loaded then
         Textrender.Fonts.Reset (Font);
         return -1;
      end if;

      for Codepoint of Probe_Codepoints loop
         if Textrender.Fonts.Lookup_Glyph (Font, Codepoint, Glyph) = Textrender.Fonts.Glyph_Found
           and then not Glyph.Is_Empty
         then
            Score := Score + 1;
         end if;
      end loop;
      Textrender.Fonts.Reset (Font);
      return Score;
   exception
      when Swallowed : others =>
         Guikit.Errors.Note (Swallowed, Unit_Name);
         Textrender.Fonts.Reset (Font);
         return -1;
   end Glyph_Coverage_Score;

   function Default_Font_Path
     (Font_Directories : Path_List := Default_Font_Directories;
      Override         : String := "")
      return String
   is
      --  What the answer depends on: the override and the folders.
      Key        : Unbounded_String := To_Unbounded_String (Override);
      Best_Path  : Unbounded_String;
      Best_Score : Integer := -1;

      procedure Remember (Path : String) is
      begin
         Default_Cache.Store (Key, To_Unbounded_String (Path));
      end Remember;
   begin
      for Folder of Font_Directories loop
         Append (Key, ASCII.NUL & Folder);
      end loop;
      declare
         Cached : constant Unbounded_String := Default_Cache.Lookup (Key);
      begin
         if Length (Cached) > 0 then
            return To_String (Cached);
         end if;
      end;

      if Is_Loadable_Font (Override) then
         Remember (Override);
         return Override;
      end if;

      for Font of Known_Fonts loop
         if Font.Primary then
            for Path of Locations (Font, Font_Directories) loop
               if Is_Font_File (Path)
                 and then not Is_Known_Unsupported_Renderer_Font (Path)
                 and then Is_Loadable_Font (Path)
               then
                  Remember (Path);
                  return Path;
               end if;
            end loop;
         end if;
      end loop;

      for Path of Candidate_Fonts (Font_Directories) loop
         declare
            Score : constant Integer := Glyph_Coverage_Score (Path);
         begin
            if Score > Best_Score then
               Best_Path := To_Unbounded_String (Path);
               Best_Score := Score;
            end if;
         end;
      end loop;

      if Best_Score >= 0 then
         Remember (To_String (Best_Path));
         return To_String (Best_Path);
      end if;

      return "";
   exception
      when Swallowed : others =>
         Guikit.Errors.Note (Swallowed, Unit_Name);
         return "";
   end Default_Font_Path;

   function Fallback_Font_Paths
     (Primary          : String;
      Font_Directories : Path_List := Default_Font_Directories;
      Colour_Bitmaps   : Boolean := False)
      return Path_List
   is
      Result : Path_List;

      procedure Consider (Path : String; Sample : Natural := 0) is
      begin
         if Path = "" or else Path = Primary then
            return;
         end if;
         for Existing of Result loop
            if Existing = Path then
               return;
            end if;
         end loop;
         if Loads (Path, Sample) then
            Result.Append (Path);
         end if;
      end Consider;

      --  Name in every one of the host's font folders: the system's, then the
      --  one a font installed without administrator rights lands in.
      procedure Consider_In_Font_Directories (Name : String) is
      begin
         for Folder of Font_Directories loop
            Consider (Join (Folder, Name));
         end loop;
      end Consider_In_Font_Directories;
   begin
      for Rank in 1 .. Last_Text_Fallback loop
         for Font of Known_Fonts loop
            if Font.Text_Fallback = Rank then
               for Path of Locations (Font, Font_Directories) loop
                  Consider (Path, Font.Sample);
               end loop;
            end if;
         end loop;
      end loop;

      --  Colour emoji, and last on purpose. The chain is resolved by asking
      --  each font whether it maps a codepoint and taking the first that says
      --  yes, and these fonts map far more than emoji -- arrows, stars, the
      --  check mark. Ahead of the text fonts it would capture characters they
      --  draw perfectly well. Noto Color Emoji is also looked for by name in
      --  the host's font folders: Windows and macOS ship none, so it is
      --  wherever its user installed it. These hold PNGs, so they are only
      --  worth listing to an application that decodes them.
      if Colour_Bitmaps then
         Consider ("/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf");
         Consider_In_Font_Directories ("NotoColorEmoji.ttf");
         Consider ("/System/Library/Fonts/Apple Color Emoji.ttc");
      end if;

      --  The layered kind, which costs a reader nothing: a COLR/CPAL emoji is
      --  outlines and a palette, both of which Textrender reads on its own.
      --  For an application without an image decoder these are the only
      --  emoji fonts it can draw.
      Consider_In_Font_Directories ("seguiemj.ttf");
      Consider ("/usr/share/fonts/truetype/twemoji/TwemojiMozilla.ttf");
      Consider ("/usr/share/fonts/TTF/TwemojiMozilla.ttf");
      Consider_In_Font_Directories ("TwemojiMozilla.ttf");

      return Result;
   exception
      when Swallowed : others =>
         Guikit.Errors.Note (Swallowed, Unit_Name);
         return Guikit.Text.Font_Path_Vectors.Empty_Vector;
   end Fallback_Font_Paths;

   function Monospace_Families
     (Font_Directories : Path_List := Default_Font_Directories)
      return Font_Family_Vectors.Vector
   is
      --  A chooser lists every family, so the scan is not held to the
      --  primary's budget of fonts.
      Max_Listed_Fonts : constant Natural := 4_096;

      type Candidate is record
         Name  : Unbounded_String;
         Path  : Unbounded_String;
         Rank  : Natural := Natural'Last;
         Mono  : Boolean := False;
      end record;
      package Candidate_Vectors is new Ada.Containers.Vectors (Positive, Candidate);

      Paths      : Path_List;
      Scanned    : Natural := 0;
      Candidates : Candidate_Vectors.Vector;
      Result     : Font_Family_Vectors.Vector;
      package Sorting is new Guikit.Text.Font_Path_Vectors.Generic_Sorting;

      --  How regular a style is: a family is listed with its most regular face.
      function Style_Rank (Style : String) return Natural is
         Lower : constant String := To_Lower (Style);
      begin
         if Lower in "regular" | "book" | "roman" | "normal" | "text" | "" then
            return 0;
         elsif Lower = "medium" then
            return 1;
         else
            return 2;
         end if;
      end Style_Rank;

      --  The family's name has Mono as a word, or ends in it (FreeMono).
      function Names_Mono (Name : String) return Boolean is
         Start : Natural := Name'First;
      begin
         for Index in Name'Range loop
            if Name (Index) in ' ' | '-' | '_' or else Index = Name'Last then
               declare
                  Last : constant Natural := (if Index = Name'Last then Index else Index - 1);
               begin
                  if Last - Start + 1 >= 4 and then Name (Last - 3 .. Last) = "Mono" then
                     return True;
                  end if;
               end;
               Start := Index + 1;
            end if;
         end loop;
         return False;
      end Names_Mono;

      --  A face for text: loads and draws, and is not a colour font (which
      --  Is_Loadable_Font accepts for its colour glyphs).
      function Is_Text_Font (Path : String) return Boolean is
         Font   : Textrender.Fonts.Font;
         Colour : Boolean;
      begin
         if Textrender.Fonts.Load (Font, Path) /= Textrender.Fonts.Loaded then
            Textrender.Fonts.Reset (Font);
            return False;
         end if;
         Colour := Textrender.Fonts.Has_Colour_Bitmaps (Font) or else Textrender.Fonts.Has_Colour_Layers (Font)
           or else Textrender.Fonts.Is_Bitmap_Only (Font);
         Textrender.Fonts.Reset (Font);
         return not Colour and then Is_Loadable_Font (Path);
      end Is_Text_Font;

      function Before (Left, Right : Font_Family) return Boolean is
        (To_Lower (To_String (Left.Name)) < To_Lower (To_String (Right.Name)));
      package Family_Sorting is new Font_Family_Vectors.Generic_Sorting (Before);
   begin
      for Root of Font_Directories loop
         Scan_Font_Directory (Paths, Root, 0, Scanned, Max_Listed_Fonts, Collections => True);
         exit when Scanned >= Max_Scanned_Font_Entries;
      end loop;
      Sorting.Sort (Paths);

      for File of Paths loop
         for Index in 0 .. Natural'Min (Natural'Max (1, Textrender.Fonts.Face_Count (File)), 64) - 1 loop
            declare
               Face : constant Textrender.Font_Faces.Face_Description := Textrender.Font_Faces.Describe (File, Index);
               Path : constant String := Textrender.Fonts.Face_Path (File, Index);
            begin
               if Face.Valid then
                  declare
                     Rank  : constant Natural := Style_Rank (To_String (Face.Style));
                     Found : Boolean := False;
                  begin
                     for Each of Candidates loop
                        if Each.Name = Face.Family then
                           Found := True;
                           Each.Mono := Each.Mono or else Face.Fixed_Pitch;
                           if Rank < Each.Rank then
                              Each.Rank := Rank;
                              Each.Path := To_Unbounded_String (Path);
                           end if;
                           exit;
                        end if;
                     end loop;
                     if not Found then
                        Candidates.Append
                          (Candidate'(Name => Face.Family, Path => To_Unbounded_String (Path), Rank => Rank,
                            Mono => Face.Fixed_Pitch or else Names_Mono (To_String (Face.Family))));
                     end if;
                  end;
               end if;
            end;
         end loop;
      end loop;

      for Each of Candidates loop
         if Each.Mono and then Is_Text_Font (To_String (Each.Path)) then
            Result.Append (Font_Family'(Name => Each.Name, Path => Each.Path));
         end if;
      end loop;
      Family_Sorting.Sort (Result);
      return Result;
   exception
      when Failure : others =>
         Guikit.Errors.Note (Failure, Unit_Name);
         return Result;
   end Monospace_Families;

   function Text_Families
     (Font_Directories : Path_List := Default_Font_Directories)
      return Text_Family_Vectors.Vector
   is
      Max_Listed_Fonts : constant Natural := 4_096;

      --  The four faces a family is chosen by, and Other for the rest.
      type Slot is (Regular, Bold, Italic, Bold_Italic, Other);
      type Slot_Paths is array (Slot) of Unbounded_String;
      type Candidate is record
         Name  : Unbounded_String;
         Paths : Slot_Paths;
      end record;
      package Candidate_Vectors is new Ada.Containers.Vectors (Positive, Candidate);

      Paths      : Path_List;
      Scanned    : Natural := 0;
      Candidates : Candidate_Vectors.Vector;
      Result     : Text_Family_Vectors.Vector;
      package Sorting is new Guikit.Text.Font_Path_Vectors.Generic_Sorting;

      function Slot_Of (Style : String) return Slot is
         Lower : constant String := To_Lower (Style);
      begin
         if Lower in "regular" | "book" | "roman" | "normal" | "text" | "" then
            return Regular;
         elsif Lower = "bold" then
            return Bold;
         elsif Lower in "italic" | "oblique" | "book italic" | "book oblique" then
            return Italic;
         elsif Lower in "bold italic" | "bold oblique" then
            return Bold_Italic;
         else
            return Other;
         end if;
      end Slot_Of;

      function Is_Text_Font (Path : String) return Boolean is
         Font   : Textrender.Fonts.Font;
         Colour : Boolean;
      begin
         if Textrender.Fonts.Load (Font, Path) /= Textrender.Fonts.Loaded then
            Textrender.Fonts.Reset (Font);
            return False;
         end if;
         Colour := Textrender.Fonts.Has_Colour_Bitmaps (Font) or else Textrender.Fonts.Has_Colour_Layers (Font)
           or else Textrender.Fonts.Is_Bitmap_Only (Font);
         Textrender.Fonts.Reset (Font);
         return not Colour and then Is_Loadable_Font (Path);
      end Is_Text_Font;

      function Before (Left, Right : Text_Family) return Boolean is
        (To_Lower (To_String (Left.Name)) < To_Lower (To_String (Right.Name)));
      package Family_Sorting is new Text_Family_Vectors.Generic_Sorting (Before);
   begin
      for Root of Font_Directories loop
         Scan_Font_Directory (Paths, Root, 0, Scanned, Max_Listed_Fonts, Collections => True);
         exit when Scanned >= Max_Scanned_Font_Entries;
      end loop;
      Sorting.Sort (Paths);

      for File of Paths loop
         for Index in 0 .. Natural'Min (Natural'Max (1, Textrender.Fonts.Face_Count (File)), 64) - 1 loop
            declare
               Face : constant Textrender.Font_Faces.Face_Description := Textrender.Font_Faces.Describe (File, Index);
               Path : constant Unbounded_String := To_Unbounded_String (Textrender.Fonts.Face_Path (File, Index));
            begin
               if Face.Valid and then Length (Face.Family) > 0 then
                  declare
                     Kind  : constant Slot := Slot_Of (To_String (Face.Style));
                     Found : Boolean := False;
                  begin
                     for Each of Candidates loop
                        if Each.Name = Face.Family then
                           Found := True;
                           if Length (Each.Paths (Kind)) = 0 then
                              Each.Paths (Kind) := Path;
                           end if;
                           exit;
                        end if;
                     end loop;
                     if not Found then
                        declare
                           Added : Candidate := (Name => Face.Family, Paths => [others => Null_Unbounded_String]);
                        begin
                           Added.Paths (Kind) := Path;
                           Candidates.Append (Added);
                        end;
                     end if;
                  end;
               end if;
            end;
         end loop;
      end loop;

      for Each of Candidates loop
         declare
            Main : constant Unbounded_String :=
              (if Length (Each.Paths (Regular)) > 0 then Each.Paths (Regular) else Each.Paths (Other));
         begin
            if Length (Main) > 0 and then Is_Text_Font (To_String (Main)) then
               Result.Append (Text_Family'(Name        => Each.Name,
                                           Regular     => Main,
                                           Bold        => Each.Paths (Bold),
                                           Italic      => Each.Paths (Italic),
                                           Bold_Italic => Each.Paths (Bold_Italic)));
            end if;
         end;
      end loop;
      Family_Sorting.Sort (Result);
      return Result;
   exception
      when Failure : others =>
         Guikit.Errors.Note (Failure, Unit_Name);
         return Result;
   end Text_Families;

end Guikit.Fonts;
