package body Guikit.Font_Setting is

   use Ada.Strings.Unbounded;

   protected Store is
      procedure Get_Families (List : out Guikit.Fonts.Font_Family_Vectors.Vector; Known : out Boolean);
      procedure Keep_Families (List : Guikit.Fonts.Font_Family_Vectors.Vector);
      procedure Get_Verdict (Path : String; Usable : out Boolean; Known : out Boolean);
      procedure Keep_Verdict (Path : String; Usable : Boolean);
   private
      Listed       : Guikit.Fonts.Font_Family_Vectors.Vector;
      Listed_Known : Boolean := False;
      Last         : UString;
      Last_Usable  : Boolean := False;
      Last_Known   : Boolean := False;
   end Store;

   protected body Store is
      procedure Get_Families (List : out Guikit.Fonts.Font_Family_Vectors.Vector; Known : out Boolean) is
      begin
         List := Listed;
         Known := Listed_Known;
      end Get_Families;

      procedure Keep_Families (List : Guikit.Fonts.Font_Family_Vectors.Vector) is
      begin
         Listed := List;
         Listed_Known := True;
      end Keep_Families;

      procedure Get_Verdict (Path : String; Usable : out Boolean; Known : out Boolean) is
      begin
         Known := Last_Known and then To_String (Last) = Path;
         Usable := Known and then Last_Usable;
      end Get_Verdict;

      procedure Keep_Verdict (Path : String; Usable : Boolean) is
      begin
         Last := To_Unbounded_String (Path);
         Last_Usable := Usable;
         Last_Known := True;
      end Keep_Verdict;
   end Store;

   function Families return Guikit.Fonts.Font_Family_Vectors.Vector is
      List  : Guikit.Fonts.Font_Family_Vectors.Vector;
      Known : Boolean;
   begin
      Store.Get_Families (List, Known);
      if not Known then
         List := Guikit.Fonts.Monospace_Families;
         Store.Keep_Families (List);
      end if;
      return List;
   end Families;

   function File_Name (Path : String) return String is
   begin
      for Index in reverse Path'Range loop
         if Path (Index) in '/' | '\' then
            return Path (Index + 1 .. Path'Last);
         end if;
      end loop;
      return Path;
   end File_Name;

   function Field
     (Chosen    : String;
      Label     : String;
      Automatic : String;
      Help      : String := "") return Guikit.Settings_Panel.Field
   is
      Values : Guikit.Settings_Panel.UString_Vectors.Vector;
      Labels : Guikit.Settings_Panel.UString_Vectors.Vector;
      Listed : Boolean := Chosen = "";
   begin
      Values.Append (To_Unbounded_String (""));
      Labels.Append (To_Unbounded_String (Automatic));
      for Family of Families loop
         Values.Append (Family.Path);
         Labels.Append (Family.Name);
         Listed := Listed or else To_String (Family.Path) = Chosen;
      end loop;
      if not Listed then
         Values.Append (To_Unbounded_String (Chosen));
         Labels.Append (To_Unbounded_String (File_Name (Chosen)));
      end if;
      return
        (Key           => To_Unbounded_String (Key),
         Label         => To_Unbounded_String (Label),
         Kind          => Guikit.Settings_Panel.Dropdown,
         Value         => To_Unbounded_String (Chosen),
         Option_Values => Values,
         Option_Labels => Labels,
         Option_Icons  => <>,
         Min           => 0,
         Max           => 0,
         Enabled       => True,
         Help          => To_Unbounded_String (Help),
         Display       => <>);
   end Field;

   function Font_For (Chosen : String; Default : String) return String is
      Usable, Known : Boolean;
   begin
      if Chosen = "" then
         return Default;
      end if;
      Store.Get_Verdict (Chosen, Usable, Known);
      if not Known then
         Usable := Guikit.Fonts.Is_Loadable_Font (Chosen);
         Store.Keep_Verdict (Chosen, Usable);
      end if;
      return (if Usable then Chosen else Default);
   end Font_For;

end Guikit.Font_Setting;
