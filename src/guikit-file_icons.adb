with Ada.Characters.Handling;

package body Guikit.File_Icons is

   function Id (Kind : Icon_Kind) return String is
     (case Kind is
         when Folder       => "folder",
         when Folder_Empty => "folder-empty",
         when Text         => "text",
         when Image        => "image",
         when Executable   => "executable",
         when Link         => "link",
         when Ada_Source   => "ada",
         when Markdown     => "markdown",
         when Archive      => "archive",
         when Audio        => "audio",
         when Video        => "video",
         when Pdf          => "pdf",
         when Document     => "document",
         when Spreadsheet  => "spreadsheet",
         when Unknown      => "unknown");

   function Definition
     (Icon_Id       : String;
      High_Contrast : Boolean := False;
      Producer      : String := "")
      return String
   is
      LF : constant String := [1 => ASCII.LF];

      --  A page's folded corner.
      Corner_Role : constant String := (if High_Contrast then "border" else "muted");

      --  One line of the definition.
      function L (Line : String) return String is (Line & LF);

      function Header (Grid : String) return String is
        (L (Producer & Guikit.Draw.Icon_Format_Name) & L ("name=" & Icon_Id) & L ("grid=" & Grid));

      --  A page on the 32-unit grid with a folded top-right corner (a
      --  triangle). The filetype's glyph is painted over it.
      function Page (Glyph : String) return String is
        (Header ("32")
         & L ("rect=5,0,13,32,base")
         & L ("rect=18,7,9,25,base")
         & L ("tri=18,0,27,7,18,7," & Corner_Role)
         & Glyph);
   begin
      if Icon_Id = "folder" then
         return Header ("32")
           & L ("rect=0,1,13,8,base")
           & L ("tri=13,1,13,9,19,9,base")
           & L ("rect=0,9,32,22,base")
           & L ("rect=0,9,32,4,accent")
           & L ("rect=3,16,26,1,border");
      elsif Icon_Id = "folder-empty" then
         --  The folder's outline, with nothing inside.
         return Header ("32")
           & L ("rect=0,1,13,8,base")
           & L ("tri=13,1,13,9,19,9,base")
           & L ("rect=0,9,32,4,base")
           & L ("rect=0,27,32,4,base")
           & L ("rect=0,9,4,22,base")
           & L ("rect=28,9,4,22,base");
      elsif Icon_Id = "text" then
         return Header ("64")
           & L ("rect=10,0,27,64,base")
           & L ("rect=37,15,17,49,base")
           & L ("tri=37,0,54,15,37,15," & Corner_Role)
           & L ("rect=17,25,30,3,border")
           & L ("rect=17,34,30,4,border")
           & L ("rect=17,44,30,4,border")
           & L ("rect=17,54,20,4,border");
      elsif Icon_Id = "image" then
         return Page
           (L ("rect=7,12,18,16,accent")
            & L ("rect=10,15,4,3,base")
            & L ("tri=7,28,16,16,21,28,border")
            & L ("tri=15,28,21,21,25,28,border"));
      elsif Icon_Id = "executable" then
         return Page
           (L ("tri=10,12,10,22,18,17,accent")
            & L ("rect=12,25,10,2,border"));
      elsif Icon_Id = "link" then
         return Page
           (L ("tri=12,25,15,25,22,12,accent")
            & L ("tri=15,25,22,12,22,15,accent")
            & L ("tri=15,10,25,10,25,20,accent"));
      elsif Icon_Id = "unknown" then
         --  A blank page: nothing is known of it, and nothing is claimed.
         return Page ("");
      elsif Icon_Id = "ada" then
         return Page
           (L ("tri=15,11,17,11,10,30,accent")
            & L ("tri=15,11,10,30,12,30,accent")
            & L ("tri=15,11,17,11,22,30,accent")
            & L ("tri=17,11,22,30,20,30,accent")
            & L ("rect=12,22,8,3,border"));
      elsif Icon_Id = "markdown" then
         return Page
           (L ("rect=9,11,2,11,border")
            & L ("rect=21,11,2,11,border")
            & L ("tri=10,11,22,11,16,18,border")
            & L ("rect=15,22,2,4,accent")
            & L ("tri=12,25,20,25,16,30,accent"));
      elsif Icon_Id = "archive" then
         return Page
           (L ("rect=14,9,2,2,border")
            & L ("rect=16,11,2,2,border")
            & L ("rect=14,13,2,2,border")
            & L ("rect=16,15,2,2,border")
            & L ("rect=14,17,2,2,border")
            & L ("rect=12,20,8,8,accent")
            & L ("rect=15,22,2,4,base"));
      elsif Icon_Id = "audio" then
         return Page
           (L ("rect=18,11,2,14,accent")
            & L ("rect=18,11,6,3,accent")
            & L ("rect=12,22,8,6,accent"));
      elsif Icon_Id = "video" then
         return Page
           (L ("rect=8,12,16,15,accent")
            & L ("tri=13,15,13,24,21,19,base"));
      elsif Icon_Id = "pdf" then
         return Page
           (L ("rect=8,12,16,8,accent")
            & L ("rect=9,23,14,2,border")
            & L ("rect=9,27,9,2,border"));
      elsif Icon_Id = "document" then
         return Page
           (L ("rect=9,11,14,4,accent")
            & L ("rect=9,18,14,2,border")
            & L ("rect=9,22,14,2,border")
            & L ("rect=9,26,9,2,border"));
      elsif Icon_Id = "spreadsheet" then
         return Page
           (L ("rect=8,11,16,17,border")
            & L ("rect=9,12,6,4,accent")
            & L ("rect=16,12,7,4,accent")
            & L ("rect=9,17,6,4,base")
            & L ("rect=16,17,7,4,base")
            & L ("rect=9,22,6,5,base")
            & L ("rect=16,22,7,5,base"));
      else
         return "";
      end if;
   end Definition;

   function Kind_Of_Name
     (Name         : String;
      Is_Directory : Boolean := False)
      return Icon_Kind
   is
      Dot : Natural := 0;
   begin
      if Is_Directory then
         return Folder;
      end if;
      for Index in reverse Name'Range loop
         exit when Name (Index) in '/' | '\';
         if Name (Index) = '.' then
            Dot := Index;
            exit;
         end if;
      end loop;
      if Dot = 0 or else Dot = Name'Last then
         return Unknown;
      end if;

      declare
         Ext : constant String := Ada.Characters.Handling.To_Lower (Name (Dot + 1 .. Name'Last));
      begin
         if Ext in "txt" | "log" | "ini" | "cfg" | "conf" | "toml" | "yaml" | "yml" | "json" | "xml"
                 | "html" | "htm" | "css" | "js" | "ts" | "c" | "h" | "cpp" | "hpp" | "py" | "rs" | "go"
                 | "java" | "sh" | "bat" | "ps1" | "gpr" | "tex" | "rst" | "srt"
         then
            return Text;
         elsif Ext in "ads" | "adb" | "ada" then
            return Ada_Source;
         elsif Ext in "md" | "markdown" then
            return Markdown;
         elsif Ext in "png" | "jpg" | "jpeg" | "gif" | "bmp" | "webp" | "tif" | "tiff" | "svg" | "ico"
                    | "xpm" | "ppm" | "pgm" | "pbm" | "heic" | "avif"
         then
            return Image;
         elsif Ext in "zip" | "7z" | "tar" | "gz" | "tgz" | "bz2" | "tbz2" | "xz" | "txz" | "zst" | "rar"
                    | "jar" | "cab" | "iso" | "deb" | "rpm" | "dmg"
         then
            return Archive;
         elsif Ext in "mp3" | "wav" | "flac" | "ogg" | "oga" | "opus" | "m4a" | "aac" | "wma" | "mid" | "midi" then
            return Audio;
         elsif Ext in "mp4" | "mkv" | "webm" | "avi" | "mov" | "wmv" | "m4v" | "mpg" | "mpeg" | "flv" then
            return Video;
         elsif Ext = "pdf" then
            return Pdf;
         elsif Ext in "doc" | "docx" | "odt" | "rtf" | "pages" | "ppt" | "pptx" | "odp" | "epub" then
            return Document;
         elsif Ext in "xls" | "xlsx" | "ods" | "csv" | "tsv" | "numbers" then
            return Spreadsheet;
         elsif Ext in "exe" | "msi" | "com" | "appimage" | "bin" | "run" then
            return Executable;
         elsif Ext in "lnk" | "url" | "desktop" then
            return Link;
         else
            return Unknown;
         end if;
      end;
   end Kind_Of_Name;

   procedure Draw
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles   : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Kind        : Icon_Kind;
      X           : Natural;
      Y           : Natural;
      Size        : Natural;
      Behind      : Guikit.Draw.Render_Color := Guikit.Draw.Pane_Color)
   is
      use Guikit.Draw;

      Asset : constant Icon_Asset := Parse_Icon_Asset (Definition (Id (Kind)));

      Is_Folder : constant Boolean := Kind in Folder | Folder_Empty;

      function Color_Of (Role : Icon_Asset_Color_Role) return Render_Color is
        (case Role is
            when Icon_Asset_Base   => (if Is_Folder then Icon_Folder_Color else Icon_Document_Color),
            when Icon_Asset_Accent =>
              (case Kind is
                  when Archive                 => Accent_Yellow_Color,
                  when Audio                   => Accent_Purple_Color,
                  when Video | Pdf             => Accent_Red_Color,
                  when Spreadsheet             => Accent_Green_Color,
                  when Executable | Ada_Source => Icon_Program_Color,
                  when others                  => Selection_Color),
            --  What is drawn on a page is cut out of it in the colour behind.
            when Icon_Asset_Border => (if Is_Folder or else Kind in Image | Link then Border_Color else Behind),
            when Icon_Asset_Muted  => Muted_Text_Color);

      --  A grid coordinate on the frame, snapped to a whole pixel.
      function PX (G : Natural) return Natural is (X + (G * Size) / Asset.Grid);
      function PY (G : Natural) return Natural is (Y + (G * Size) / Asset.Grid);
   begin
      if not Asset.Valid or else Size = 0 or else Size > 4096
        or else X > Clip_Width or else Y > Clip_Height
        or else X + Size > Clip_Width or else Y + Size > Clip_Height
      then
         return;
      end if;

      for Rect of Asset.Rectangles loop
         declare
            Left   : constant Natural := PX (Rect.Grid_X);
            Top    : constant Natural := PY (Rect.Grid_Y);
            Right  : constant Natural := PX (Rect.Grid_X + Rect.Grid_W);
            Bottom : constant Natural := PY (Rect.Grid_Y + Rect.Grid_H);
         begin
            Rectangles.Append
              (Rectangle_Command'
                 (X      => Left,
                  Y      => Top,
                  Width  => (if Right > Left then Right - Left else 1),
                  Height => (if Bottom > Top then Bottom - Top else 1),
                  Color  => Color_Of (Rect.Role)));
         end;
      end loop;

      for Tri of Asset.Triangles loop
         Triangles.Append
           (Triangle_Command'
              (X1 => Float (PX (Tri.X1)), Y1 => Float (PY (Tri.Y1)),
               X2 => Float (PX (Tri.X2)), Y2 => Float (PY (Tri.Y2)),
               X3 => Float (PX (Tri.X3)), Y3 => Float (PY (Tri.Y3)),
               Color => Color_Of (Tri.Role)));
      end loop;
   end Draw;

end Guikit.File_Icons;
