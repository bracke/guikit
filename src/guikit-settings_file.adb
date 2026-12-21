with Ada.Directories;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Hostkit.Fs;

package body Guikit.Settings_File is

   use Ada.Strings.Unbounded;

   function Folder (App : String) return String is
      Config : constant String := Hostkit.Fs.Config_Directory;
   begin
      return (if Config = "" then "" else Hostkit.Fs.Join (Config, App));
   end Folder;

   function Path (App : String) return String is
      Dir : constant String := Folder (App);
   begin
      return (if Dir = "" then "" else Hostkit.Fs.Join (Dir, "settings"));
   end Path;

   function Parse (Text : String) return Value_Maps.Map is
      Result : Value_Maps.Map;
      First  : Natural := Text'First;
   begin
      while First <= Text'Last loop
         declare
            Last : Natural := First;
         begin
            while Last <= Text'Last and then Text (Last) not in ASCII.LF | ASCII.CR loop
               Last := Last + 1;
            end loop;
            declare
               Line : constant String := Text (First .. Last - 1);
            begin
               for Eq in Line'Range loop
                  if Line (Eq) = '=' then
                     if Eq > Line'First then
                        Result.Include (Line (Line'First .. Eq - 1), Line (Eq + 1 .. Line'Last));
                     end if;
                     exit;
                  end if;
               end loop;
            end;
            First := Last + 1;
         end;
      end loop;
      return Result;
   end Parse;

   function Serialize (Values : Value_Maps.Map) return String is
      Text : Unbounded_String;
   begin
      for C in Values.Iterate loop
         Append (Text, Value_Maps.Key (C) & "=" & Value_Maps.Element (C) & ASCII.LF);
      end loop;
      return To_String (Text);
   end Serialize;

   function Load (App : String) return Value_Maps.Map is
      File_Path : constant String := Path (App);
      File      : Ada.Text_IO.File_Type;
      Text      : Unbounded_String;
   begin
      if File_Path = "" or else not Ada.Directories.Exists (File_Path) then
         return Value_Maps.Empty_Map;
      end if;
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, File_Path);
      while not Ada.Text_IO.End_Of_File (File) loop
         Append (Text, Ada.Text_IO.Get_Line (File) & ASCII.LF);
      end loop;
      Ada.Text_IO.Close (File);
      return Parse (To_String (Text));
   exception
      when others =>
         --  A file that cannot be read gives no values: the app then uses
         --  its defaults, as on a first start.
         if Ada.Text_IO.Is_Open (File) then
            Ada.Text_IO.Close (File);
         end if;
         return Value_Maps.Empty_Map;
   end Load;

   function Value (App : String; Key : String) return String is
      Values : constant Value_Maps.Map := Load (App);
   begin
      return (if Values.Contains (Key) then Values.Element (Key) else "");
   end Value;

   procedure Set (App : String; Key : String; Value : String) is
      File_Path : constant String := Path (App);
      Temp      : constant String := File_Path & ".tmp";
      Values    : Value_Maps.Map := Load (App);
      File      : Ada.Text_IO.File_Type;
   begin
      if File_Path = "" then
         return;
      end if;
      Values.Include (Key, Value);
      Ada.Directories.Create_Path (Folder (App));
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Temp, Form => "shared=no");
      Ada.Text_IO.Put (File, Serialize (Values));
      Ada.Text_IO.Close (File);
      if not Hostkit.Fs.Replace_File (Source => Temp, Target => File_Path)
        and then Ada.Directories.Exists (Temp)
      then
         Ada.Directories.Delete_File (Temp);
      end if;
   exception
      when others =>
         --  A folder that cannot be written keeps the old file: the choice
         --  still applies until the app ends, it is only not kept.
         if Ada.Text_IO.Is_Open (File) then
            Ada.Text_IO.Close (File);
         end if;
         begin
            if Ada.Directories.Exists (Temp) then
               Ada.Directories.Delete_File (Temp);
            end if;
         exception
            when others =>
               --  A stray temporary file is left for the next save to replace.
               null;
         end;
   end Set;

end Guikit.Settings_File;
