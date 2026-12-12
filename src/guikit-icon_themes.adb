with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;

with GNAT.Directory_Operations;
with GNAT.OS_Lib;

package body Guikit.Icon_Themes is

   use type Ada.Directories.File_Kind;

   --  index.theme, settings.ini and kdeglobals are a few KiB to a few dozen
   --  (hicolor's lists every size of every context); one larger than this is
   --  not one, and is not read.
   Max_Settings_Bytes : constant := 1024 * 1024;

   --  How deep Inherits is followed: real themes go two or three deep.
   Max_Inherit_Depth : constant := 16;

   Extensions : constant array (Image_Format) of String (1 .. 4) := [PNG => ".png", SVG => ".svg", XPM => ".xpm"];

   package String_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type => String, Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");

   --  Blanks around a key, a value or a line: spaces, tabs, and the CRs of
   --  a file written with Windows line ends (one or, copied through a text
   --  mode once too often, more).
   Blanks : constant Ada.Strings.Maps.Character_Set := Ada.Strings.Maps.To_Set (" " & ASCII.HT & ASCII.CR);

   function Trimmed (Text : String) return String is
     (Ada.Strings.Fixed.Trim (Text, Blanks, Blanks));

   function Join (Folder : String; Name : String) return String is
     (if Folder'Length > 0 and then Folder (Folder'Last) in '/' | '\' then Folder & Name
      else Folder & "/" & Name);

   function Env (Name : String) return String is
     (if Ada.Environment_Variables.Exists (Name) then Ada.Environment_Variables.Value (Name) else "");

   function Is_Directory (Path : String) return Boolean is
   begin
      return Path /= "" and then Ada.Directories.Exists (Path)
        and then Ada.Directories.Kind (Path) = Ada.Directories.Directory;
   exception
      when others =>
         --  A path the host will not answer for (a bad name, no permission)
         --  is no folder to look in.
         return False;
   end Is_Directory;

   --  An ordinary file (a link to one followed): never a FIFO or a device,
   --  which a decoder that opens it could block on.
   function Is_File (Path : String) return Boolean is
   begin
      return Path /= "" and then Ada.Directories.Exists (Path)
        and then Ada.Directories.Kind (Path) = Ada.Directories.Ordinary_File;
   exception
      when others =>
         --  A path the host will not answer for is no icon to offer.
         return False;
   end Is_File;

   --  An icon or theme name: one path component, not "." or "..".
   function Is_Plain_Name (Name : String) return Boolean is
     (Name /= "" and then Name /= "." and then Name /= ".."
      and then (for all C of Name => C not in '/' | '\' | ASCII.NUL));

   --  A theme subdirectory as index.theme names it: relative, and never
   --  climbing out of the theme with a ".." component.
   function Is_Theme_Relative (Path : String) return Boolean is
      Start : Positive := Path'First;
   begin
      if Path = "" or else Path (Path'First) = '/' or else (for some C of Path => C in '\' | ASCII.NUL) then
         return False;
      end if;
      for I in Path'Range loop
         if Path (I) = '/' or else I = Path'Last then
            declare
               Last : constant Natural := (if Path (I) = '/' then I - 1 else I);
            begin
               if Path (Start .. Last) = ".." then
                  return False;
               end if;
            end;
            Start := I + 1;
         end if;
      end loop;
      return True;
   end Is_Theme_Relative;

   --  Text separated by Separator, each piece trimmed, empty pieces left out.
   function Split (Text : String; Separator : Character) return Path_List is
      Result : Path_List;
      Start  : Positive := Text'First;
   begin
      for I in Text'First .. Text'Last + 1 loop
         if I > Text'Last or else Text (I) = Separator then
            declare
               Piece : constant String := Trimmed (Text (Start .. I - 1));
            begin
               if Piece /= "" then
                  Result.Append (Piece);
               end if;
            end;
            Start := I + 1;
         end if;
      end loop;
      return Result;
   end Split;

   function To_Natural (Text : String; Default : Natural) return Natural is
   begin
      if Text = "" or else (for some C of Text => C not in '0' .. '9') or else Text'Length > 6 then
         return Default;
      end if;
      return Natural'Value (Text);
   end To_Natural;

   --  The keys of the INI-style file at Path, by "group" & NUL & "key".
   --  Localized keys ("Name[da]") are of no use here and left out. Empty
   --  when the file is missing, not an ordinary file, or too large.
   function Read_Keys (Path : String) return String_Maps.Map is
      use Ada.Streams.Stream_IO;
      Result : String_Maps.Map;
      File   : File_Type;
   begin
      if not Is_File (Path) then
         return Result;
      end if;
      Open (File, In_File, Path, Form => "shared=yes");
      if Size (File) > Max_Settings_Bytes then
         Close (File);
         return Result;
      end if;
      declare
         Text  : String (1 .. Natural (Size (File)));
         Group : Unbounded_String;
         Start : Positive := 1;
      begin
         String'Read (Stream (File), Text);
         Close (File);
         for I in 1 .. Text'Last + 1 loop
            if I > Text'Last or else Text (I) = ASCII.LF then
               declare
                  Line   : constant String := Trimmed (Text (Start .. I - 1));
                  Equals : constant Natural := Ada.Strings.Fixed.Index (Line, "=");
               begin
                  if Line = "" or else Line (Line'First) in '#' | ';' then
                     null;
                  elsif Line (Line'First) = '[' and then Line (Line'Last) = ']' then
                     Group := To_Unbounded_String (Line (Line'First + 1 .. Line'Last - 1));
                  elsif Equals > Line'First then
                     declare
                        Key : constant String := Trimmed (Line (Line'First .. Equals - 1));
                     begin
                        if Ada.Strings.Fixed.Index (Key, "[") = 0 then
                           Result.Include
                             (To_String (Group) & ASCII.NUL & Key, Trimmed (Line (Equals + 1 .. Line'Last)));
                        end if;
                     end;
                  end if;
               end;
               Start := I + 1;
            end if;
         end loop;
      end;
      return Result;
   exception
      when others =>
         --  A file that cannot be read says nothing: its theme or setting is
         --  passed over, as if it were absent, and the keys read so far stand.
         if Is_Open (File) then
            Close (File);
         end if;
         return Result;
   end Read_Keys;

   function Value (Keys : String_Maps.Map; Group : String; Key : String) return String is
     (if Keys.Contains (Group & ASCII.NUL & Key) then Keys.Element (Group & ASCII.NUL & Key) else "");

   function Base_Directories (Home : String; Data_Directories : Path_List) return Path_List is
      Result : Path_List;

      procedure Add (Folder : String) is
      begin
         if GNAT.OS_Lib.Is_Absolute_Path (Folder) and then not Result.Contains (Folder) then
            Result.Append (Folder);
         end if;
      end Add;
   begin
      if Home /= "" then
         Add (Join (Home, ".icons"));
      end if;
      for Data of Data_Directories loop
         if GNAT.OS_Lib.Is_Absolute_Path (Data) then
            Add (Join (Data, "icons"));
         end if;
      end loop;
      for Data of Data_Directories loop
         if GNAT.OS_Lib.Is_Absolute_Path (Data) then
            Add (Join (Data, "pixmaps"));
         end if;
      end loop;
      return Result;
   end Base_Directories;

   function Default_Base_Directories return Path_List is
      Home      : constant String := Env ("HOME");
      Data_Home : constant String := Env ("XDG_DATA_HOME");
      Data_Dirs : constant String := Env ("XDG_DATA_DIRS");
      Data      : Path_List;
   begin
      if Data_Home /= "" then
         Data.Append (Data_Home);
      elsif Home /= "" then
         Data.Append (Join (Home, ".local/share"));
      end if;
      Data.Append_Vector (Split ((if Data_Dirs = "" then "/usr/local/share:/usr/share" else Data_Dirs), ':'));
      return Base_Directories (Home, Data);
   end Default_Base_Directories;

   function Theme_Name (Config_Directories : Path_List; Desktops : String) return String is
      On_KDE : constant Boolean :=
        (for some Desktop of Split (Desktops, ':') => Ada.Characters.Handling.To_Upper (Desktop) = "KDE");

      --  The theme File in Folder names under Group/Key, quotes around it
      --  taken off; "" when it names none, or not a theme's name.
      function Configured (Folder : String; File : String; Group : String; Key : String) return String is
         Found    : constant String := Value (Read_Keys (Join (Folder, File)), Group, Key);
         Unquoted : constant String :=
           (if Found'Length >= 2 and then Found (Found'First) = '"' and then Found (Found'Last) = '"'
            then Found (Found'First + 1 .. Found'Last - 1)
            else Found);
      begin
         return (if Is_Plain_Name (Unquoted) then Unquoted else "");
      end Configured;
   begin
      --  The user's folder first, and all of what it says before any of the
      --  system's: a user's gtk-3.0 choice outranks a system-wide gtk-4.0 one.
      for Folder of Config_Directories loop
         declare
            KDE_Choice : constant String :=
              (if On_KDE then Configured (Folder, "kdeglobals", "Icons", "Theme") else "");
            GTK_4      : constant String :=
              Configured (Folder, "gtk-4.0/settings.ini", "Settings", "gtk-icon-theme-name");
            GTK_3      : constant String :=
              Configured (Folder, "gtk-3.0/settings.ini", "Settings", "gtk-icon-theme-name");
         begin
            if KDE_Choice /= "" then
               return KDE_Choice;
            elsif GTK_4 /= "" then
               return GTK_4;
            elsif GTK_3 /= "" then
               return GTK_3;
            end if;
         end;
      end loop;
      return (if On_KDE then "breeze" else "Adwaita");
   end Theme_Name;

   function Default_Theme_Name return String is
      Home        : constant String := Env ("HOME");
      Config_Home : constant String := Env ("XDG_CONFIG_HOME");
      Config_Dirs : constant String := Env ("XDG_CONFIG_DIRS");
      Folders     : Path_List;
   begin
      if Config_Home /= "" then
         Folders.Append (Config_Home);
      elsif Home /= "" then
         Folders.Append (Join (Home, ".config"));
      end if;
      Folders.Append_Vector (Split ((if Config_Dirs = "" then "/etc/xdg" else Config_Dirs), ':'));
      return Theme_Name (Folders, Env ("XDG_CURRENT_DESKTOP"));
   end Default_Theme_Name;

   --  hicolor's directories, for a host that has icons in hicolor folders but
   --  no hicolor index.theme (the hicolor-icon-theme package not installed):
   --  the specification's fixed sizes and the scalable folder, application
   --  icons only.
   function Built_In_Hicolor return Directory_Vectors.Vector is
      Result : Directory_Vectors.Vector;
      Sizes  : constant array (Positive range <>) of Positive := [16, 22, 24, 32, 48, 64, 96, 128, 256, 512];
   begin
      for Size of Sizes loop
         declare
            Side : constant String := Trimmed (Positive'Image (Size));
         begin
            Result.Append
              (Theme_Directory'
                 (Path     => To_Unbounded_String (Side & "x" & Side & "/apps"),
                  Kind     => Threshold,
                  Size     => Size,
                  Min_Size => Size,
                  Max_Size => Size,
                  others   => <>));
         end;
      end loop;
      Result.Append
        (Theme_Directory'
           (Path => To_Unbounded_String ("scalable/apps"), Kind => Scalable, Size => 128,
            Min_Size => 1, Max_Size => 512, others => <>));
      return Result;
   end Built_In_Hicolor;

   --  Read the theme Name under Bases: its folders, its directories and the
   --  themes it inherits from. False when no base directory holds it.
   function Load_Theme
     (Bases   : Path_List;
      Name    : String;
      Result  : out Theme;
      Parents : out Path_List)
      return Boolean
   is
      Index : Unbounded_String;
   begin
      Result := (Name => To_Unbounded_String (Name), others => <>);
      Parents.Clear;
      for Base of Bases loop
         declare
            Root : constant String := Join (Base, Name);
         begin
            if Is_Directory (Root) then
               Result.Roots.Append (Root);
               if Index = Null_Unbounded_String and then Is_File (Join (Root, "index.theme")) then
                  Index := To_Unbounded_String (Join (Root, "index.theme"));
               end if;
            end if;
         end;
      end loop;

      if Index = Null_Unbounded_String then
         if Name = "hicolor" and then not Result.Roots.Is_Empty then
            Result.Directories := Built_In_Hicolor;
            return True;
         end if;
         return False;
      end if;

      declare
         Keys    : constant String_Maps.Map := Read_Keys (To_String (Index));
         Listed  : Path_List := Split (Value (Keys, "Icon Theme", "Directories"), ',');
         Seen    : Name_Sets.Set;
      begin
         Listed.Append_Vector (Split (Value (Keys, "Icon Theme", "ScaledDirectories"), ','));
         Parents := Split (Value (Keys, "Icon Theme", "Inherits"), ',');
         for Path of Listed loop
            declare
               Size      : constant Natural := To_Natural (Value (Keys, Path, "Size"), 0);
               Kind_Text : constant String := Value (Keys, Path, "Type");
               Kind      : constant Directory_Kind :=
                 (if Kind_Text = "Fixed" then Fixed elsif Kind_Text = "Scalable" then Scalable else Threshold);
            begin
               --  A directory without a valid Size is not usable, and one listed
               --  twice is the same directory.
               if Size > 0 and then Is_Theme_Relative (Path) and then not Seen.Contains (Path) then
                  Seen.Insert (Path);
                  Result.Directories.Append
                    (Theme_Directory'
                      (Path      => To_Unbounded_String (Path),
                      Kind      => Kind,
                      Size      => Size,
                      Scale     => Positive'Max (1, To_Natural (Value (Keys, Path, "Scale"), 1)),
                      Min_Size  => Positive'Max (1, To_Natural (Value (Keys, Path, "MinSize"), Size)),
                      Max_Size  => Positive'Max (1, To_Natural (Value (Keys, Path, "MaxSize"), Size)),
                      Threshold => To_Natural (Value (Keys, Path, "Threshold"), 2)));
               end if;
            end;
         end loop;
      end;
      return True;
   end Load_Theme;

   procedure Open
     (R                : in out Resolver;
      Theme            : String;
      Base_Directories : Path_List;
      Formats          : Format_Set := All_Formats)
   is
      Visited : Name_Sets.Set;

      procedure Add (Name : String; Depth : Natural) is
         Item    : Icon_Themes.Theme;
         Parents : Path_List;
      begin
         if Depth > Max_Inherit_Depth or else not Is_Plain_Name (Name) or else Visited.Contains (Name) then
            return;
         end if;
         Visited.Insert (Name);
         if Load_Theme (R.Bases, Name, Item, Parents) then
            R.Chain.Append (Item);
            for Parent of Parents loop
               Add (Parent, Depth + 1);
            end loop;
         end if;
      end Add;
   begin
      R.Chain.Clear;
      R.Listings.Clear;
      R.Bases := Base_Directories;
      R.Formats := Formats;
      if Theme /= "" then
         Add (Theme, 0);
      end if;
      Add ("hicolor", 0);
   end Open;

   --  Whether Folder holds the ordinary file Name. Folder's names are read
   --  once, by readdir alone: a theme's folders hold thousands of icons, and
   --  asking each entry what it is (as Ada.Directories' search does) cost a
   --  launcher listing its applications a third of a million calls. Only the
   --  name found is asked, and it counts only if it is an ordinary file. A
   --  folder that cannot be read holds nothing.
   function Holds (R : in out Resolver; Folder : String; Name : String) return Boolean is
   begin
      if not R.Listings.Contains (Folder) then
         declare
            Names  : Name_Sets.Set;
            Handle : GNAT.Directory_Operations.Dir_Type;
            Entry_Name : String (1 .. 1024);
            Last   : Natural;
         begin
            if Is_Directory (Folder) then
               begin
                  GNAT.Directory_Operations.Open (Handle, Folder);
                  loop
                     GNAT.Directory_Operations.Read (Handle, Entry_Name, Last);
                     exit when Last = 0;
                     Names.Include (Entry_Name (1 .. Last));
                  end loop;
                  GNAT.Directory_Operations.Close (Handle);
               exception
                  when others =>
                     --  A folder that stops being readable holds what was read
                     --  of it: looking icons up goes on in the other folders.
                     if GNAT.Directory_Operations.Is_Open (Handle) then
                        GNAT.Directory_Operations.Close (Handle);
                     end if;
               end;
            end if;
            R.Listings.Insert (Folder, Names);
         end;
      end if;
      return R.Listings.Constant_Reference (Folder).Contains (Name) and then Is_File (Join (Folder, Name));
   end Holds;

   function Matches (D : Theme_Directory; Size : Positive; Scale : Positive) return Boolean is
     (D.Scale = Scale
      and then
        (case D.Kind is
            when Fixed     => D.Size = Size,
            when Scalable  => Size in D.Min_Size .. D.Max_Size,
            when Threshold => Size + D.Threshold >= D.Size and then Size <= D.Size + D.Threshold));

   --  How far D is from Size at Scale, in device pixels, as the specification
   --  measures it.
   function Distance (D : Theme_Directory; Size : Positive; Scale : Positive) return Natural is
      Wanted : constant Natural := Size * Scale;
      Low    : Natural;
      High   : Natural;
   begin
      case D.Kind is
         when Fixed =>
            return abs (D.Size * D.Scale - Wanted);
         when Scalable =>
            Low := D.Min_Size * D.Scale;
            High := D.Max_Size * D.Scale;
         when Threshold =>
            Low := Natural'Max (0, D.Size - D.Threshold) * D.Scale;
            High := (D.Size + D.Threshold) * D.Scale;
      end case;
      if Wanted < Low then
         return Low - Wanted;
      elsif Wanted > High then
         return Wanted - High;
      end if;
      return 0;
   end Distance;

   --  Name in one theme: a matching directory's file, else the closest one's.
   function Lookup_In
     (R     : in out Resolver;
      T     : Theme;
      Name  : String;
      Size  : Positive;
      Scale : Positive)
      return String
   is
      Closest          : Unbounded_String;
      Closest_Distance : Natural := Natural'Last;
   begin
      for D of T.Directories loop
         if Matches (D, Size, Scale) then
            for Root of T.Roots loop
               for Format in Image_Format loop
                  if R.Formats (Format) then
                     declare
                        Folder : constant String := Join (Root, To_String (D.Path));
                     begin
                        if Holds (R, Folder, Name & Extensions (Format)) then
                           return Join (Folder, Name & Extensions (Format));
                        end if;
                     end;
                  end if;
               end loop;
            end loop;
         end if;
      end loop;

      for D of T.Directories loop
         for Root of T.Roots loop
            for Format in Image_Format loop
               if R.Formats (Format) then
                  declare
                     Folder : constant String := Join (Root, To_String (D.Path));
                  begin
                     if Holds (R, Folder, Name & Extensions (Format))
                       and then Distance (D, Size, Scale) < Closest_Distance
                     then
                        Closest := To_Unbounded_String (Join (Folder, Name & Extensions (Format)));
                        Closest_Distance := Distance (D, Size, Scale);
                     end if;
                  end;
               end if;
            end loop;
         end loop;
      end loop;
      return To_String (Closest);
   end Lookup_In;

   function Lookup (R : in out Resolver; Name : String; Size : Positive; Scale : Positive) return String is
   begin
      if not Is_Plain_Name (Name) then
         return "";
      end if;
      for T of R.Chain loop
         declare
            Found : constant String := Lookup_In (R, T, Name, Size, Scale);
         begin
            if Found /= "" then
               return Found;
            end if;
         end;
      end loop;

      --  Unthemed: a file of that name directly in a base directory.
      for Base of R.Bases loop
         for Format in Image_Format loop
            if R.Formats (Format) and then Holds (R, Base, Name & Extensions (Format)) then
               return Join (Base, Name & Extensions (Format));
            end if;
         end loop;
      end loop;
      return "";
   end Lookup;

   function Find
     (R     : in out Resolver;
      Icon  : String;
      Size  : Positive;
      Scale : Positive := 1)
      return String
   is
   begin
      if Icon = "" or else (for some C of Icon => C = ASCII.NUL) then
         return "";
      elsif (for some C of Icon => C in '/' | '\') then
         return (if GNAT.OS_Lib.Is_Absolute_Path (Icon) and then Is_File (Icon) then Icon else "");
      end if;

      declare
         Found : constant String := Lookup (R, Icon, Size, Scale);
         Lower : constant String := Ada.Characters.Handling.To_Lower (Icon);
      begin
         if Found /= "" then
            return Found;
         end if;
         for Format in Image_Format loop
            if Lower'Length > 4 and then Lower (Lower'Last - 3 .. Lower'Last) = Extensions (Format) then
               return Lookup (R, Icon (Icon'First .. Icon'Last - 4), Size, Scale);
            end if;
         end loop;
         return "";
      end;
   end Find;

   function Theme_Chain (R : Resolver) return Path_List is
      Result : Path_List;
   begin
      for T of R.Chain loop
         Result.Append (To_String (T.Name));
      end loop;
      return Result;
   end Theme_Chain;

end Guikit.Icon_Themes;
