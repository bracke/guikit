with Ada.Strings.Unbounded;

with Guikit.Fonts;
with Guikit.Settings_Panel;

package Guikit.Font_Setting is
   --  The font setting an app's settings offer: Automatic, or an installed
   --  monospaced family (the text is laid out in fixed cells). The families are
   --  found once; whether a chosen font loads is asked once per font.

   --  The key the font field carries.
   Key : constant String := "font";

   --  The installed monospaced families, found the first time and kept.
   --
   --  @return The families by name.
   function Families return Guikit.Fonts.Font_Family_Vectors.Vector;

   --  The settings form's font row: Automatic (value ""), then each family
   --  by name, its file the value; a chosen font no longer listed stays a
   --  choice, by its file name.
   --
   --  @param Chosen The setting's font file, or "" for automatic.
   --  @param Label The row's label.
   --  @param Automatic The word for the automatic choice.
   --  @param Help The text shown under the row while it is focused.
   --  @return The field.
   function Field
     (Chosen    : String;
      Label     : String;
      Automatic : String;
      Help      : String := "") return Guikit.Settings_Panel.Field;

   --  The font to draw with: Chosen when it loads, else Default.
   --
   --  @param Chosen The setting's font file, or "" for automatic.
   --  @param Default The font the app finds itself.
   --  @return Path of the font to draw with.
   function Font_For (Chosen : String; Default : String) return String;

   --  A font file's name to show for it: the file part of its path.
   --
   --  @param Path A font file, perhaps File#N.
   --  @return The file's name.
   function File_Name (Path : String) return String;

private

   --  Variable-length text used to assemble font options.
   subtype UString is Ada.Strings.Unbounded.Unbounded_String;

end Guikit.Font_Setting;
