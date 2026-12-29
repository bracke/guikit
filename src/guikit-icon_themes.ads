with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Containers.Indefinite_Hashed_Sets;
with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Vectors;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;

package Guikit.Icon_Themes is
   --  Icon lookup by name, as the freedesktop Icon Theme Specification has it:
   --  the file an icon name ("org.gnome.Terminal", "firefox") stands for, at a
   --  wanted size and scale, in the user's icon theme.
   --
   --  A theme is a folder of the same name under each base directory ($HOME/.icons,
   --  then <data dir>/icons for each XDG data directory, most important first --
   --  a Flatpak's exported icons are found there). Its index.theme, read from
   --  the first base directory that has one, lists the theme's subdirectories,
   --  each with its size, scale and type (Fixed, Scalable or Threshold), and the
   --  themes it inherits from. A name is looked up in the theme, then in each
   --  inherited theme (depth first), then in hicolor, the fallback every
   --  application installs into: the first theme with an icon of that name
   --  answers, with the file whose directory matches the size and scale, or else
   --  the closest. Last come the unthemed files directly in a base directory
   --  (<data dir>/pixmaps among them).
   --
   --  A Resolver remembers each directory's listing, so looking up a list of
   --  names reads each directory once rather than asking after each candidate
   --  file. Where the user's theme is configured, and which directories are the
   --  base directories, are the caller's to say: Default_Theme_Name and
   --  Default_Base_Directories are the portable guess from the environment for an
   --  application without a platform layer of its own.

   --  Ordered paths in the sequence supplied by the host.
   package Path_Vectors is new Ada.Containers.Indefinite_Vectors
     (Index_Type => Positive, Element_Type => String);
   --  Ordered file or directory names used for lookup.
   subtype Path_List is Path_Vectors.Vector;

   --  The image formats an icon file may be in, by the specification's own
   --  three extensions.
   --
   --  @enum PNG Portable Network Graphics bitmap.
   --  @enum SVG Scalable Vector Graphics drawing.
   --  @enum XPM X PixMap bitmap.
   type Image_Format is (PNG, SVG, XPM);

   --  Which formats a lookup may answer with: those the caller can decode.
   type Format_Set is array (Image_Format) of Boolean;

   --  Default set of image formats accepted during icon lookup.
   All_Formats : constant Format_Set := [others => True];

   --  The specification's base directories for icons: Home/.icons, then the
   --  "icons" folder of each data directory, then the "pixmaps" folder of
   --  each (unthemed icons, /usr/share/pixmaps among them). Relative folders
   --  are left out, and each folder is listed once.
   --
   --  @param Home The user's home folder, or "" for none.
   --  @param Data_Directories The XDG data directories, most important first
   --    ($XDG_DATA_HOME, then $XDG_DATA_DIRS).
   --  @return The base directories, most important first, existing or not.
   function Base_Directories (Home : String; Data_Directories : Path_List) return Path_List;

   --  Base_Directories from the environment: $HOME, $XDG_DATA_HOME (else
   --  ~/.local/share) and $XDG_DATA_DIRS (else /usr/local/share and /usr/share).
   --
   --  @return The base directories, most important first.
   function Default_Base_Directories return Path_List;

   --  The icon theme the user chose, as the desktop records it: on KDE (named
   --  in Desktops) the [Icons] Theme of kdeglobals; then gtk-icon-theme-name in
   --  the [Settings] of gtk-4.0/settings.ini and gtk-3.0/settings.ini. The
   --  configuration directories are read in order, all three files of one
   --  before any of the next, so the user's own choice wins over the
   --  system's. Where none says, the desktop's own default: breeze on KDE,
   --  else Adwaita.
   --
   --  @param Config_Directories The XDG configuration directories, the user's
   --    first ($XDG_CONFIG_HOME, then $XDG_CONFIG_DIRS).
   --  @param Desktops The current desktops, colon-separated, as
   --    $XDG_CURRENT_DESKTOP gives them ("KDE", "ubuntu:GNOME").
   --  @return The theme's name; never "".
   function Theme_Name (Config_Directories : Path_List; Desktops : String) return String;

   --  Theme_Name from the environment: $XDG_CONFIG_HOME (else ~/.config),
   --  $XDG_CONFIG_DIRS (else /etc/xdg) and $XDG_CURRENT_DESKTOP.
   --
   --  @return The theme's name; never "".
   function Default_Theme_Name return String;

   --  Icon lookup in one theme and those it falls back to, with the
   --  directory listings it has read.
   type Resolver is tagged limited private;

   --  Make R look icons up in Theme, the themes it inherits from and hicolor,
   --  under Base_Directories, answering only with files in Formats. A theme
   --  no base directory holds is passed over; a theme named twice in the
   --  inheritance is read once, and inheritance deeper than 16 is not followed.
   --  Forgets the listings an earlier Open read.
   --
   --  @param R The resolver.
   --  @param Theme The theme's name (Theme_Name), or "" for hicolor alone.
   --  @param Base_Directories Where themes are looked for (Base_Directories).
   --  @param Formats The formats the caller can decode.
   procedure Open
     (R                : in out Resolver;
      Theme            : String;
      Base_Directories : Path_List;
      Formats          : Format_Set := All_Formats);

   --  The file an icon stands for, at Size by Scale pixels: an absolute path
   --  that names an existing file is that file; a name is looked up as the
   --  package description says. A name given with an image extension
   --  ("firefox.png", which the specification does not allow but entries
   --  write) is looked up without it when it is not found as it is.
   --
   --  @param R The resolver (Open).
   --  @param Icon An icon name, or an absolute path.
   --  @param Size The wanted size, in logical pixels.
   --  @param Scale The display's scale factor.
   --  @return The icon file's path, or "" when there is none.
   function Find
     (R     : in out Resolver;
      Icon  : String;
      Size  : Positive;
      Scale : Positive := 1)
      return String;

   --  The themes R looks in, in order: the one asked for, those it inherits
   --  from, and hicolor, each only if found.
   --
   --  @param R The resolver (Open).
   --  @return The themes' names.
   function Theme_Chain (R : Resolver) return Path_List;

private

   use Ada.Strings.Unbounded;

   --  Rule used to match requested and advertised icon sizes.
   --
   --  @enum Fixed Use the nominal size.
   --  @enum Scalable Accept sizes in the advertised range.
   --  @enum Threshold Accept the nominal size within a tolerance.
   type Directory_Kind is (Fixed, Scalable, Threshold);

   --  One subdirectory of a theme, as its index.theme describes it.
   --
   --  @field Kind Size matching rule.
   --  @field Size Nominal size before scaling.
   --  @field Scale Pixel scaling factor.
   --  @field Min_Size Smallest scalable size.
   --  @field Max_Size Largest scalable size.
   --  @field Threshold Allowed distance from the nominal size.
   type Theme_Directory is record
      Path      : Unbounded_String;  --  below the theme's folder, as "48x48/apps"
      Kind      : Directory_Kind := Threshold;
      Size      : Positive := 1;
      Scale     : Positive := 1;
      Min_Size  : Positive := 1;
      Max_Size  : Positive := 1;
      Threshold : Natural := 2;
   end record;

   --  Directory metadata in theme search order.
   package Directory_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Theme_Directory);

   --  One parsed icon theme.
   --
   --  @field Name Theme directory name.
   --  @field Directories Indexed subdirectories to search.
   type Theme is record
      Name        : Unbounded_String;
      Directories : Directory_Vectors.Vector;
      --  The theme's folder under each base directory that has one.
      Roots       : Path_List;
   end record;

   --  Themes in inheritance and fallback order.
   package Theme_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Theme);

   --  File names present in a single icon directory.
   package Name_Sets is new Ada.Containers.Indefinite_Hashed_Sets
     (Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Elements => "=");

   --  Cached directory contents keyed by path.
   package Listing_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Name_Sets.Set,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=",
      "="             => Name_Sets."=");

   --  Search policy and cached metadata for icon resolution.
   --
   --  @field Chain Themes in priority order.
   --  @field Bases Root directories searched for themes.
   --  @field Formats Permitted image encodings.
   type Resolver is tagged limited record
      Chain    : Theme_Vectors.Vector;
      Bases    : Path_List;
      Formats  : Format_Set := All_Formats;
      --  The file names each directory holds, read the first time it is asked.
      Listings : Listing_Maps.Map;
   end record;

end Guikit.Icon_Themes;
