with Ada.Directories;
with Ada.Streams.Stream_IO;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Icon_Themes;

--  Builds a small tree of base directories under the working directory -- a
--  theme split across two of them, a parent it inherits from (and that
--  inherits it back), hicolor icons without hicolor's index.theme, and an
--  unthemed pixmap -- and looks names up in it.
package body Guikit_Suite.Icon_Themes is

   use AUnit.Assertions;
   package IT renames Guikit.Icon_Themes;

   type Icon_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Icon_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Icon_Test_Case);

   procedure Test_Lookup (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Base_Directories (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Theme_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   Root : constant String := Ada.Directories.Compose (Ada.Directories.Current_Directory, "icon_themes_fixture");

   function Path (Relative : String) return String is (Root & "/" & Relative);

   --  Write Text to Relative under Root, making its folders: byte for byte,
   --  so a line end is what the test wrote on every host (a text file on
   --  Windows would turn each LF into CR LF).
   procedure Put (Relative : String; Text : String := "") is
      File : Ada.Streams.Stream_IO.File_Type;
   begin
      Ada.Directories.Create_Path (Ada.Directories.Containing_Directory (Path (Relative)));
      Ada.Streams.Stream_IO.Create (File, Ada.Streams.Stream_IO.Out_File, Path (Relative));
      String'Write (Ada.Streams.Stream_IO.Stream (File), Text);
      Ada.Streams.Stream_IO.Close (File);
   end Put;

   procedure Clean is
   begin
      if Ada.Directories.Exists (Root) then
         Ada.Directories.Delete_Tree (Root);
      end if;
   end Clean;

   function List (A : String; B : String := ""; C : String := "") return IT.Path_List is
      Result : IT.Path_List;
   begin
      for Item of IT.Path_Vectors.Vector'([A, B, C]) loop
         if Item /= "" then
            Result.Append (Item);
         end if;
      end loop;
      return Result;
   end List;

   LF : constant Character := ASCII.LF;

   overriding function Name (T : Icon_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit icon themes");
   end Name;

   overriding procedure Register_Tests (T : in out Icon_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Lookup'Access,
         "a name is found by size and scale, through inheritance, hicolor and the unthemed fallback");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Base_Directories'Access, "base directories are ~/.icons, then each data dir's icons, then pixmaps");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Theme_Name'Access, "the user's theme comes from kdeglobals or GTK settings, the user's first");
   end Register_Tests;

   procedure Test_Lookup (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Bases : IT.Path_List;
      R     : IT.Resolver;
      SVG_Only : IT.Resolver;
      Chain : IT.Path_List;
   begin
      Clean;
      Put ("data1/icons/mine/index.theme",
           "[Icon Theme]" & LF & "Name=Mine" & LF & "Name[da]=Min" & LF
           & "Inherits=parent" & LF
           & "Directories=48x48/apps,24x24/apps,scalable/apps,../../escape" & LF
           & "ScaledDirectories=48x48@2/apps" & LF & LF
           & "[48x48/apps]" & LF & "Size=48" & LF & "Type=Fixed" & LF & LF
           & "[24x24/apps]" & LF & "Size=24" & LF & "Type=Fixed" & LF & LF
           & "[scalable/apps]" & ASCII.CR & LF & "Size=64" & LF & "Type=Scalable" & LF
           & "MinSize=16" & LF & "MaxSize=40" & LF & LF
           & "[48x48@2/apps]" & LF & "Size=48" & LF & "Scale=2" & LF & "Type=Fixed" & LF & LF
           & "[../../escape]" & LF & "Size=48" & LF & "Type=Fixed" & LF);
      Put ("data1/icons/mine/48x48/apps/exact.png");
      Put ("data1/icons/mine/48x48/apps/both.png");
      Put ("data1/icons/mine/48x48/apps/both.svg");
      Put ("data1/icons/mine/24x24/apps/small.png");
      Put ("data1/icons/mine/scalable/apps/vector.svg");
      Put ("data1/icons/mine/48x48@2/apps/hidpi.png");
      Put ("data1/escape/escape.png");
      --  The theme's other half, in a later base directory without an index.
      Put ("data2/icons/mine/48x48/apps/split.png");
      Put ("data1/icons/parent/index.theme",
           "[Icon Theme]" & LF & "Inherits=mine" & LF & "Directories=48x48/apps" & LF & LF
           & "[48x48/apps]" & LF & "Size=48" & LF);
      Put ("data1/icons/parent/48x48/apps/inherited.png");
      --  hicolor icons, as a Flatpak exports them, and no hicolor index.theme.
      Put ("data2/icons/hicolor/48x48/apps/org.example.Flat.png");
      Put ("data2/pixmaps/legacy.xpm");

      Bases := IT.Base_Directories (Path ("home"), List (Path ("data1"), Path ("data2")));
      R.Open ("mine", Bases);
      Chain := IT.Theme_Chain (R);
      Assert (Natural (Chain.Length) = 3 and then Chain (1) = "mine" and then Chain (2) = "parent"
              and then Chain (3) = "hicolor",
              "the chain is the theme, its parent (read once despite the cycle), then hicolor");

      Assert (R.Find ("exact", 48) = Path ("data1/icons/mine/48x48/apps/exact.png"), "an exact size match");
      Assert (R.Find ("small", 48) = Path ("data1/icons/mine/24x24/apps/small.png"),
              "with no match, the closest size the theme has");
      Assert (R.Find ("vector", 32) = Path ("data1/icons/mine/scalable/apps/vector.svg"),
              "a scalable directory matches inside its MinSize .. MaxSize");
      Assert (R.Find ("hidpi", 48, Scale => 2) = Path ("data1/icons/mine/48x48@2/apps/hidpi.png"),
              "a scaled directory matches its own scale");
      Assert (R.Find ("both", 48) = Path ("data1/icons/mine/48x48/apps/both.png"), "PNG before SVG");
      Assert (R.Find ("split", 48) = Path ("data2/icons/mine/48x48/apps/split.png"),
              "a theme's folder in a later base directory is part of it");
      Assert (R.Find ("inherited", 48) = Path ("data1/icons/parent/48x48/apps/inherited.png"),
              "a name the theme lacks is found in the theme it inherits from");
      Assert (R.Find ("org.example.Flat", 48) = Path ("data2/icons/hicolor/48x48/apps/org.example.Flat.png"),
              "hicolor answers last, even without its index.theme");
      Assert (R.Find ("legacy", 48) = Path ("data2/pixmaps/legacy.xpm"), "an unthemed file in a base directory");
      Assert (R.Find ("exact.png", 48) = Path ("data1/icons/mine/48x48/apps/exact.png"),
              "a name written with its extension is found without it");
      Assert (R.Find ("escape", 48) = "", "index.theme cannot name a directory outside its theme");
      Assert (R.Find ("missing", 48) = "", "a name no theme has is not found");
      Assert (R.Find (Path ("data2/pixmaps/legacy.xpm"), 48) = Path ("data2/pixmaps/legacy.xpm"),
              "an absolute path to a file is that file");
      Assert (R.Find (Path ("data2/pixmaps/none.png"), 48) = "", "an absolute path to nothing is nothing");
      Assert (R.Find ("mine/48x48/apps/exact", 48) = "", "a relative path is not a name");
      Assert (R.Find ("..", 48) = "", "'..' is not a name");

      SVG_Only.Open ("mine", Bases, Formats => [IT.SVG => True, others => False]);
      Assert (SVG_Only.Find ("both", 48) = Path ("data1/icons/mine/48x48/apps/both.svg"),
              "only the formats asked for are answered with");
      Assert (SVG_Only.Find ("exact", 48) = "", "a PNG is no answer when PNG is not asked for");

      R.Open ("not-installed", Bases);
      Chain := IT.Theme_Chain (R);
      Assert (Natural (Chain.Length) = 1 and then Chain (1) = "hicolor", "a theme not installed leaves hicolor");
      Clean;
   end Test_Lookup;

   procedure Test_Base_Directories (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Bases : constant IT.Path_List :=
        IT.Base_Directories ("/home/u", List ("/home/u/.local/share", "relative/share", "/usr/share"));
   begin
      Assert (Natural (Bases.Length) = 5, "three icons folders and two pixmaps folders; the relative one is dropped");
      Assert (Bases (1) = "/home/u/.icons", "~/.icons first");
      Assert (Bases (2) = "/home/u/.local/share/icons", "then the data home's icons");
      Assert (Bases (3) = "/usr/share/icons", "then each data dir's icons");
      Assert (Bases (4) = "/home/u/.local/share/pixmaps" and then Bases (5) = "/usr/share/pixmaps",
              "the pixmaps folders last");
   end Test_Base_Directories;

   procedure Test_Theme_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Folders : constant IT.Path_List := List (Path ("user"), Path ("system"));
   begin
      Clean;
      Assert (IT.Theme_Name (Folders, "GNOME") = "Adwaita", "nothing configured: Adwaita");
      Assert (IT.Theme_Name (Folders, "ubuntu:kde") = "breeze", "nothing configured on KDE: breeze");

      Put ("system/gtk-4.0/settings.ini", "[Settings]" & LF & "gtk-icon-theme-name=System-Choice" & LF);
      Assert (IT.Theme_Name (Folders, "GNOME") = "System-Choice", "a system-wide GTK setting");
      Put ("user/gtk-3.0/settings.ini",
           "[Settings]" & ASCII.CR & LF & "gtk-icon-theme-name = ""Papirus""" & ASCII.CR & LF);
      Assert (IT.Theme_Name (Folders, "GNOME") = "Papirus",
              "the user's gtk-3.0 outranks the system's gtk-4.0, quotes and CR taken off");
      Put ("user/kdeglobals", "[General]" & LF & "Theme=wrong-group" & LF & "[Icons]" & LF & "Theme=breeze-dark" & LF);
      Assert (IT.Theme_Name (Folders, "KDE") = "breeze-dark", "on KDE, kdeglobals' [Icons] Theme");
      Assert (IT.Theme_Name (Folders, "GNOME") = "Papirus", "kdeglobals is not read off KDE");
      Put ("user/kdeglobals", "[Icons]" & LF & "Theme=../escape" & LF);
      Assert (IT.Theme_Name (Folders, "KDE") = "Papirus", "a value that is no theme name is passed over");
      Put ("user/kdeglobals", "[Icons]" & ASCII.CR & ASCII.CR & LF & "Theme=Doubled" & ASCII.CR & ASCII.CR & LF);
      Assert (IT.Theme_Name (Folders, "KDE") = "Doubled", "a line ending in more than one CR still reads");
      Put ("user/kdeglobals", "");
      Assert (IT.Theme_Name (Folders, "KDE") = "Papirus", "a value that is no theme name is passed over");
      Clean;
   end Test_Theme_Name;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Icon_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Icon_Themes;
