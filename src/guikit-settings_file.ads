with Ada.Containers.Indefinite_Ordered_Maps;

package Guikit.Settings_File is
   --  An app's settings file: "key=value" lines in a file in the host's
   --  per-user configuration folder (Hostkit.Fs.Config_Directory, then
   --  "<app>/settings"), for an app with a few settings and no format of its
   --  own. A file that cannot be read gives no values; one that cannot be
   --  written is passed over.

   --  Saved settings indexed by key and iterated in key order.
   package Value_Maps is new Ada.Containers.Indefinite_Ordered_Maps (String, String);

   --  Where App's settings are kept.
   --
   --  @param App The app's folder name, as "launcher".
   --  @return The file's path, or "" where the host has no configuration folder.
   function Path (App : String) return String;

   --  The values a settings file's text gives. A line without "=" is passed
   --  over; a later line for a key wins.
   --
   --  @param Text The file's text.
   --  @return The values by key.
   function Parse (Text : String) return Value_Maps.Map;

   --  The text a settings file holds for Values, one line a key, in order.
   --
   --  @param Values The values by key.
   --  @exception Constraint_Error Empty key, '=' in a key, or CR/LF in a key or value.
   --  @return The file's text.
   function Serialize (Values : Value_Maps.Map) return String;

   --  App's saved values.
   --
   --  @param App The app's folder name.
   --  @return The values by key; none when there is no file to read.
   function Load (App : String) return Value_Maps.Map;

   --  A saved value.
   --
   --  @param App The app's folder name.
   --  @param Key The setting's key.
   --  @return Its value, or "" when it has none.
   function Value (App : String; Key : String) return String;

   --  Save a value, keeping App's others. The file is replaced at once, so a
   --  crash leaves the old one. Writers lock a sibling file across the
   --  read and replacement. Failed reads and lock failures cancel the save.
   --  @exception Constraint_Error Invalid key or value, as for Serialize.
   --
   --  @param App The app's folder name.
   --  @param Key The setting's key.
   --  @param Value Its value.
   procedure Set (App : String; Key : String; Value : String);

end Guikit.Settings_File;
