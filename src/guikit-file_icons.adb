with Ada.Characters.Handling;
with Ada.Strings.Fixed;

package body Guikit.File_Icons is

   function Id (Kind : Icon_Kind) return String is
     (case Kind is
         when Folder           => "folder",
         when Folder_Empty     => "folder-empty",
         when Text             => "text",
         when Image            => "image",
         when Executable       => "executable",
         when Link             => "link",
         when Ada_Source       => "ada",
         when Markdown         => "markdown",
         when Archive          => "archive",
         when Audio            => "audio",
         when Video            => "video",
         when Pdf              => "pdf",
         when Document         => "document",
         when Spreadsheet      => "spreadsheet",
         when Code             => "code",
         when Software_Package => "package",
         when Email            => "email",
         when Presentation     => "presentation",
         when Settings         => "settings",
         when Ebook            => "ebook",
         when Font             => "font",
         when Model            => "model",
         when Ai_Model         => "ai-model",
         when Web_Page         => "html",
         when Style_Sheet      => "css",
         when Vector_Image     => "svg",
         when Disk_Image       => "disk-image",
         when Database         => "database",
         when Certificate      => "certificate",
         when Calendar         => "calendar",
         when Contact          => "contact",
         when Subtitles        => "subtitles",
         when Library          => "library",
         when Drawing          => "drawing",
         when Unknown          => "unknown");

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

      --  The page on a grid twice as fine.
      function Fine_Page (Glyph : String) return String is
        (Header ("64")
         & L ("rect=10,0,26,64,base")
         & L ("rect=36,14,18,50,base")
         & L ("tri=36,0,54,14,36,14," & Corner_Role)
         & Glyph);

      --  The page on the 64-unit grid, Scale times as fine.
      function Large_Page (Glyph : String; Scale : Positive) return String is
         --  A number of the 64-unit grid on this one, as a definition has it.
         function N (Units : Natural) return String is
           (Ada.Strings.Fixed.Trim (Natural'Image (Units * Scale), Ada.Strings.Left));
      begin
         return Header (N (64))
           & L ("rect=" & N (10) & ",0," & N (26) & "," & N (64) & ",base")
           & L ("rect=" & N (36) & "," & N (14) & "," & N (18) & "," & N (50) & ",base")
           & L ("tri=" & N (36) & ",0," & N (54) & "," & N (14) & "," & N (36) & "," & N (14) & "," & Corner_Role)
           & Glyph;
      end Large_Page;
   begin
      if Icon_Id = "folder" then
         --  A back panel (accent), a sheet of paper (border) and the front (base).
         return Header ("128")
           & L ("rect=8,12,44,20,accent")
           & L ("rect=0,20,8,40,accent")
           & L ("rect=8,32,44,28,accent")
           & L ("rect=52,26,66,34,accent")
           & L ("rect=118,36,10,24,accent")
           & L ("rect=16,32,96,4,border")
           & L ("rect=12,36,104,24,border")
           & L ("rect=10,50,108,70,base")
           & L ("rect=0,60,10,50,base")
           & L ("rect=118,60,10,50,base")
           & L ("tri=52,12,63,26,52,26,accent")
           & L ("tri=8,20,8,12,4,13,accent")
           & L ("tri=8,20,4,13,1,16,accent")
           & L ("tri=8,20,1,16,0,20,accent")
           & L ("tri=118,36,118,26,123,27,accent")
           & L ("tri=118,36,123,27,127,31,accent")
           & L ("tri=118,36,127,31,128,36,accent")
           & L ("tri=16,36,16,32,13,33,border")
           & L ("tri=16,36,13,33,12,36,border")
           & L ("tri=112,36,112,32,115,33,border")
           & L ("tri=112,36,115,33,116,36,border")
           & L ("tri=10,60,10,50,5,51,base")
           & L ("tri=10,60,5,51,1,55,base")
           & L ("tri=10,60,1,55,0,60,base")
           & L ("tri=118,60,118,50,123,51,base")
           & L ("tri=118,60,123,51,127,55,base")
           & L ("tri=118,60,127,55,128,60,base")
           & L ("tri=10,110,10,120,5,119,base")
           & L ("tri=10,110,5,119,1,115,base")
           & L ("tri=10,110,1,115,0,110,base")
           & L ("tri=118,110,118,120,123,119,base")
           & L ("tri=118,110,123,119,127,115,base")
           & L ("tri=118,110,127,115,128,110,base");
      elsif Icon_Id = "folder-empty" then
         --  The folder's outline, with nothing inside.
         return Header ("128")
           & L ("rect=8,12,38,12,base")
           & L ("rect=0,20,12,90,base")
           & L ("rect=64,28,54,12,base")
           & L ("rect=116,38,12,72,base")
           & L ("rect=10,108,108,12,base")
           & L ("tri=46,12,52,12,46,24,base")
           & L ("tri=52,12,64,28,58,40,base")
           & L ("tri=52,12,58,40,46,24,base")
           & L ("tri=64,28,64,40,58,40,base")
           & L ("tri=8,20,8,12,4,13,base")
           & L ("tri=8,20,4,13,1,16,base")
           & L ("tri=8,20,1,16,0,20,base")
           & L ("tri=118,38,118,28,123,29,base")
           & L ("tri=118,38,123,29,127,33,base")
           & L ("tri=118,38,127,33,128,38,base")
           & L ("tri=10,110,10,120,5,119,base")
           & L ("tri=10,110,5,119,1,115,base")
           & L ("tri=10,110,1,115,0,110,base")
           & L ("tri=118,110,118,120,123,119,base")
           & L ("tri=118,110,123,119,127,115,base")
           & L ("tri=118,110,127,115,128,110,base");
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
           (L ("tri=11,8,11,24,23,16,accent"));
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
         --  A film strip: its holes, then two pictures.
         return Fine_Page
           (L ("rect=15,22,34,33,border")
            & L ("rect=18,25,4,4,base")
            & L ("rect=18,33,4,4,base")
            & L ("rect=18,41,4,4,base")
            & L ("rect=18,48,4,4,base")
            & L ("rect=42,25,4,4,base")
            & L ("rect=42,33,4,4,base")
            & L ("rect=42,41,4,4,base")
            & L ("rect=42,48,4,4,base")
            & L ("rect=25,25,14,12,accent")
            & L ("rect=25,40,14,12,accent"));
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
      elsif Icon_Id = "code" then
         return Fine_Page
           (L ("tri=23,26,28,29,19,39,border")
            & L ("tri=23,26,19,39,13,39,border")
            & L ("tri=13,39,19,39,28,49,border")
            & L ("tri=13,39,28,49,23,52,border")
            & L ("tri=41,26,36,29,45,39,border")
            & L ("tri=41,26,45,39,51,39,border")
            & L ("tri=51,39,45,39,36,49,border")
            & L ("tri=51,39,36,49,41,52,border")
            & L ("tri=33,23,38,23,31,55,accent")
            & L ("tri=33,23,31,55,26,55,accent"));
      elsif Icon_Id = "package" then
         return Fine_Page
           (L ("rect=14,22,36,9,accent")
            & L ("rect=16,33,32,22,accent")
            & L ("rect=29,22,6,17,base")
            & L ("rect=29,31,6,2,base"));
      elsif Icon_Id = "email" then
         return Fine_Page
           (L ("rect=14,25,36,26,accent")
            & L ("tri=14,25,18,25,32,38,border")
            & L ("tri=14,25,32,38,32,42,border")
            & L ("tri=50,25,46,25,32,38,border")
            & L ("tri=50,25,32,38,32,42,border"));
      elsif Icon_Id = "presentation" then
         return Fine_Page
           (L ("rect=12,20,40,3,border")
            & L ("rect=14,23,36,23,accent")
            & L ("rect=20,36,5,7,base")
            & L ("rect=29,31,5,12,base")
            & L ("rect=38,27,5,16,base")
            & L ("rect=30,46,4,7,border")
            & L ("rect=21,53,22,3,border"));
      elsif Icon_Id = "settings" then
         return Fine_Page
           (L ("rect=15,25,34,3,border")
            & L ("rect=15,38,34,3,border")
            & L ("rect=15,51,34,3,border")
            & L ("rect=36,22,6,9,accent")
            & L ("rect=21,35,6,9,accent")
            & L ("rect=33,48,6,9,accent"));
      elsif Icon_Id = "ebook" then
         return Fine_Page
           (L ("rect=17,20,30,37,accent")
            & L ("rect=21,20,2,37,border")
            & L ("rect=28,27,14,3,base")
            & L ("rect=28,33,9,3,base")
            & L ("rect=23,51,24,3,base"));
      elsif Icon_Id = "font" then
         return Fine_Page
           (L ("rect=16,21,32,6,border")
            & L ("rect=16,21,4,12,border")
            & L ("rect=44,21,4,12,border")
            & L ("rect=29,21,6,30,border")
            & L ("rect=24,47,16,4,border")
            & L ("rect=16,55,32,3,accent"));
      elsif Icon_Id = "model" then
         return Fine_Page
           (L ("tri=32,20,49,29,32,38,accent")
            & L ("tri=32,20,32,38,15,29,accent")
            & L ("tri=15,31,31,40,31,58,accent")
            & L ("tri=15,31,31,58,15,49,accent")
            & L ("tri=49,31,33,40,33,58,accent")
            & L ("tri=49,31,33,58,49,49,accent"));
      elsif Icon_Id = "ai-model" then
         --  Two four-pointed stars.
         return Large_Page
           (Scale => 4, Glyph =>
            L ("rect=94,146,36,36,accent")
            & L ("tri=94,146,130,146,112,96,accent")
            & L ("tri=130,146,130,182,180,164,accent")
            & L ("tri=94,182,130,182,112,232,accent")
            & L ("tri=94,146,94,182,44,164,accent")
            & L ("rect=171,91,18,18,accent")
            & L ("tri=171,91,189,91,180,72,accent")
            & L ("tri=189,91,189,109,208,100,accent")
            & L ("tri=171,109,189,109,180,128,accent")
            & L ("tri=171,91,171,109,152,100,accent"));
      elsif Icon_Id = "disk-image" then
         --  A disc, its hole and a gleam.
         return Large_Page
           (Scale => 4, Glyph =>
            L ("tri=200,152,198,171,190,188,accent")
            & L ("tri=200,152,190,188,179,203,accent")
            & L ("tri=200,152,179,203,164,214,accent")
            & L ("tri=200,152,164,214,147,222,accent")
            & L ("tri=200,152,147,222,128,224,accent")
            & L ("tri=200,152,128,224,109,222,accent")
            & L ("tri=200,152,109,222,92,214,accent")
            & L ("tri=200,152,92,214,77,203,accent")
            & L ("tri=200,152,77,203,66,188,accent")
            & L ("tri=200,152,66,188,58,171,accent")
            & L ("tri=200,152,58,171,56,152,accent")
            & L ("tri=200,152,56,152,58,133,accent")
            & L ("tri=200,152,58,133,66,116,accent")
            & L ("tri=200,152,66,116,77,101,accent")
            & L ("tri=200,152,77,101,92,90,accent")
            & L ("tri=200,152,92,90,109,82,accent")
            & L ("tri=200,152,109,82,128,80,accent")
            & L ("tri=200,152,128,80,147,82,accent")
            & L ("tri=200,152,147,82,164,90,accent")
            & L ("tri=200,152,164,90,179,101,accent")
            & L ("tri=200,152,179,101,190,116,accent")
            & L ("tri=200,152,190,116,198,133,accent")
            & L ("tri=154,152,153,160,149,167,base")
            & L ("tri=154,152,149,167,143,173,base")
            & L ("tri=154,152,143,173,136,177,base")
            & L ("tri=154,152,136,177,128,178,base")
            & L ("tri=154,152,128,178,120,177,base")
            & L ("tri=154,152,120,177,113,173,base")
            & L ("tri=154,152,113,173,107,167,base")
            & L ("tri=154,152,107,167,103,160,base")
            & L ("tri=154,152,103,160,102,152,base")
            & L ("tri=154,152,102,152,103,144,base")
            & L ("tri=154,152,103,144,107,137,base")
            & L ("tri=154,152,107,137,113,131,base")
            & L ("tri=154,152,113,131,120,127,base")
            & L ("tri=154,152,120,127,128,126,base")
            & L ("tri=154,152,128,126,136,127,base")
            & L ("tri=154,152,136,127,143,131,base")
            & L ("tri=154,152,143,131,149,137,base")
            & L ("tri=154,152,149,137,153,144,base")
            & L ("tri=140,152,138,158,134,162,border")
            & L ("tri=140,152,134,162,128,164,border")
            & L ("tri=140,152,128,164,122,162,border")
            & L ("tri=140,152,122,162,118,158,border")
            & L ("tri=140,152,118,158,116,152,border")
            & L ("tri=140,152,116,152,118,146,border")
            & L ("tri=140,152,118,146,122,142,border")
            & L ("tri=140,152,122,142,128,140,border")
            & L ("tri=140,152,128,140,134,142,border")
            & L ("tri=140,152,134,142,138,146,border")
            & L ("tri=128,124,144,84,168,96,base")
            & L ("tri=128,124,168,96,144,128,base"));
      elsif Icon_Id = "database" then
         --  A cylinder of three parts.
         return Large_Page
           (Scale => 4, Glyph =>
            L ("rect=68,100,120,116,accent")
            & L ("tri=188,100,185,106,177,111,accent")
            & L ("tri=188,100,177,111,163,115,accent")
            & L ("tri=188,100,163,115,147,117,accent")
            & L ("tri=188,100,147,117,128,118,accent")
            & L ("tri=188,100,128,118,109,117,accent")
            & L ("tri=188,100,109,117,93,115,accent")
            & L ("tri=188,100,93,115,79,111,accent")
            & L ("tri=188,100,79,111,71,106,accent")
            & L ("tri=188,100,71,106,68,100,accent")
            & L ("tri=188,100,68,100,71,94,accent")
            & L ("tri=188,100,71,94,79,89,accent")
            & L ("tri=188,100,79,89,93,85,accent")
            & L ("tri=188,100,93,85,109,83,accent")
            & L ("tri=188,100,109,83,128,82,accent")
            & L ("tri=188,100,128,82,147,83,accent")
            & L ("tri=188,100,147,83,163,85,accent")
            & L ("tri=188,100,163,85,177,89,accent")
            & L ("tri=188,100,177,89,185,94,accent")
            & L ("tri=188,216,185,222,177,227,accent")
            & L ("tri=188,216,177,227,163,231,accent")
            & L ("tri=188,216,163,231,147,233,accent")
            & L ("tri=188,216,147,233,128,234,accent")
            & L ("tri=188,216,128,234,109,233,accent")
            & L ("tri=188,216,109,233,93,231,accent")
            & L ("tri=188,216,93,231,79,227,accent")
            & L ("tri=188,216,79,227,71,222,accent")
            & L ("tri=188,216,71,222,68,216,accent")
            & L ("tri=188,216,68,216,71,210,accent")
            & L ("tri=188,216,71,210,79,205,accent")
            & L ("tri=188,216,79,205,93,201,accent")
            & L ("tri=188,216,93,201,109,199,accent")
            & L ("tri=188,216,109,199,128,198,accent")
            & L ("tri=188,216,128,198,147,199,accent")
            & L ("tri=188,216,147,199,163,201,accent")
            & L ("tri=188,216,163,201,177,205,accent")
            & L ("tri=188,216,177,205,185,210,accent")
            & L ("tri=184,130,182,134,188,141,base")
            & L ("tri=184,130,188,141,192,134,base")
            & L ("tri=182,134,175,138,178,147,base")
            & L ("tri=182,134,178,147,188,141,base")
            & L ("tri=175,138,162,142,164,151,base")
            & L ("tri=175,138,164,151,178,147,base")
            & L ("tri=162,142,146,144,147,154,base")
            & L ("tri=162,142,147,154,164,151,base")
            & L ("tri=146,144,128,145,128,155,base")
            & L ("tri=146,144,128,155,147,154,base")
            & L ("tri=128,145,110,144,109,154,base")
            & L ("tri=128,145,109,154,128,155,base")
            & L ("tri=110,144,94,142,92,151,base")
            & L ("tri=110,144,92,151,109,154,base")
            & L ("tri=94,142,81,138,78,147,base")
            & L ("tri=94,142,78,147,92,151,base")
            & L ("tri=81,138,74,134,68,141,base")
            & L ("tri=81,138,68,141,78,147,base")
            & L ("tri=74,134,72,130,64,134,base")
            & L ("tri=74,134,64,134,68,141,base")
            & L ("tri=184,174,182,178,188,185,base")
            & L ("tri=184,174,188,185,192,178,base")
            & L ("tri=182,178,175,182,178,191,base")
            & L ("tri=182,178,178,191,188,185,base")
            & L ("tri=175,182,162,186,164,195,base")
            & L ("tri=175,182,164,195,178,191,base")
            & L ("tri=162,186,146,188,147,198,base")
            & L ("tri=162,186,147,198,164,195,base")
            & L ("tri=146,188,128,189,128,199,base")
            & L ("tri=146,188,128,199,147,198,base")
            & L ("tri=128,189,110,188,109,198,base")
            & L ("tri=128,189,109,198,128,199,base")
            & L ("tri=110,188,94,186,92,195,base")
            & L ("tri=110,188,92,195,109,198,base")
            & L ("tri=94,186,81,182,78,191,base")
            & L ("tri=94,186,78,191,92,195,base")
            & L ("tri=81,182,74,178,68,185,base")
            & L ("tri=81,182,68,185,78,191,base")
            & L ("tri=74,178,72,174,64,178,base")
            & L ("tri=74,178,64,178,68,185,base"));
      elsif Icon_Id = "certificate" then
         --  Lines of text and a seal with its ribbons.
         return Large_Page
           (Scale => 4, Glyph =>
            L ("rect=60,88,136,12,border")
            & L ("rect=60,112,136,12,border")
            & L ("rect=60,136,56,12,border")
            & L ("tri=124,188,140,188,132,244,border")
            & L ("tri=124,188,132,244,112,232,border")
            & L ("tri=156,188,172,188,188,232,border")
            & L ("tri=156,188,188,232,164,244,border")
            & L ("tri=182,172,180,183,176,192,accent")
            & L ("tri=182,172,176,192,168,200,accent")
            & L ("tri=182,172,168,200,159,204,accent")
            & L ("tri=182,172,159,204,148,206,accent")
            & L ("tri=182,172,148,206,137,204,accent")
            & L ("tri=182,172,137,204,128,200,accent")
            & L ("tri=182,172,128,200,120,192,accent")
            & L ("tri=182,172,120,192,116,183,accent")
            & L ("tri=182,172,116,183,114,172,accent")
            & L ("tri=182,172,114,172,116,161,accent")
            & L ("tri=182,172,116,161,120,152,accent")
            & L ("tri=182,172,120,152,128,144,accent")
            & L ("tri=182,172,128,144,137,140,accent")
            & L ("tri=182,172,137,140,148,138,accent")
            & L ("tri=182,172,148,138,159,140,accent")
            & L ("tri=182,172,159,140,168,144,accent")
            & L ("tri=182,172,168,144,176,152,accent")
            & L ("tri=182,172,176,152,180,161,accent")
            & L ("tri=162,172,160,179,155,184,base")
            & L ("tri=162,172,155,184,148,186,base")
            & L ("tri=162,172,148,186,141,184,base")
            & L ("tri=162,172,141,184,136,179,base")
            & L ("tri=162,172,136,179,134,172,base")
            & L ("tri=162,172,134,172,136,165,base")
            & L ("tri=162,172,136,165,141,160,base")
            & L ("tri=162,172,141,160,148,158,base")
            & L ("tri=162,172,148,158,155,160,base")
            & L ("tri=162,172,155,160,160,165,base"));
      elsif Icon_Id = "calendar" then
         --  A calendar's sheet: its head, two rings and six days.
         return Fine_Page
           (L ("rect=15,24,34,32,border")
            & L ("rect=15,24,34,9,accent")
            & L ("rect=21,20,4,8,border")
            & L ("rect=39,20,4,8,border")
            & L ("rect=20,37,5,5,base")
            & L ("rect=30,37,5,5,base")
            & L ("rect=39,37,5,5,base")
            & L ("rect=20,46,5,5,base")
            & L ("rect=30,46,5,5,base")
            & L ("rect=39,46,5,5,base"));
      elsif Icon_Id = "contact" then
         --  A person: the head over the shoulders.
         return Large_Page
           (Scale => 4, Glyph =>
            L ("tri=160,124,159,132,156,140,accent")
            & L ("tri=160,124,156,140,151,147,accent")
            & L ("tri=160,124,151,147,144,152,accent")
            & L ("tri=160,124,144,152,136,155,accent")
            & L ("tri=160,124,136,155,128,156,accent")
            & L ("tri=160,124,128,156,120,155,accent")
            & L ("tri=160,124,120,155,112,152,accent")
            & L ("tri=160,124,112,152,105,147,accent")
            & L ("tri=160,124,105,147,100,140,accent")
            & L ("tri=160,124,100,140,97,132,accent")
            & L ("tri=160,124,97,132,96,124,accent")
            & L ("tri=160,124,96,124,97,116,accent")
            & L ("tri=160,124,97,116,100,108,accent")
            & L ("tri=160,124,100,108,105,101,accent")
            & L ("tri=160,124,105,101,112,96,accent")
            & L ("tri=160,124,112,96,120,93,accent")
            & L ("tri=160,124,120,93,128,92,accent")
            & L ("tri=160,124,128,92,136,93,accent")
            & L ("tri=160,124,136,93,144,96,accent")
            & L ("tri=160,124,144,96,151,101,accent")
            & L ("tri=160,124,151,101,156,108,accent")
            & L ("tri=160,124,156,108,159,116,accent")
            & L ("tri=68,228,72,196,96,172,border")
            & L ("tri=68,228,96,172,160,172,border")
            & L ("tri=68,228,160,172,184,196,border")
            & L ("tri=68,228,184,196,188,228,border"));
      elsif Icon_Id = "subtitles" then
         --  A speech bubble with two lines.
         return Fine_Page
           (L ("rect=14,23,36,24,border")
            & L ("rect=19,29,26,4,base")
            & L ("rect=19,37,17,4,accent")
            & L ("tri=20,46,31,46,20,56,border"));
      elsif Icon_Id = "library" then
         --  A piece of a puzzle.
         return Large_Page
           (Scale => 4, Glyph =>
            L ("rect=68,120,96,96,accent")
            & L ("tri=138,112,136,120,132,128,accent")
            & L ("tri=138,112,132,128,124,132,accent")
            & L ("tri=138,112,124,132,116,134,accent")
            & L ("tri=138,112,116,134,108,132,accent")
            & L ("tri=138,112,108,132,100,128,accent")
            & L ("tri=138,112,100,128,96,120,accent")
            & L ("tri=138,112,96,120,94,112,accent")
            & L ("tri=138,112,94,112,96,104,accent")
            & L ("tri=138,112,96,104,100,96,accent")
            & L ("tri=138,112,100,96,108,92,accent")
            & L ("tri=138,112,108,92,116,90,accent")
            & L ("tri=138,112,116,90,124,92,accent")
            & L ("tri=138,112,124,92,132,96,accent")
            & L ("tri=138,112,132,96,136,104,accent")
            & L ("tri=194,168,192,176,188,184,accent")
            & L ("tri=194,168,188,184,180,188,accent")
            & L ("tri=194,168,180,188,172,190,accent")
            & L ("tri=194,168,172,190,164,188,accent")
            & L ("tri=194,168,164,188,156,184,accent")
            & L ("tri=194,168,156,184,152,176,accent")
            & L ("tri=194,168,152,176,150,168,accent")
            & L ("tri=194,168,150,168,152,160,accent")
            & L ("tri=194,168,152,160,156,152,accent")
            & L ("tri=194,168,156,152,164,148,accent")
            & L ("tri=194,168,164,148,172,146,accent")
            & L ("tri=194,168,172,146,180,148,accent")
            & L ("tri=194,168,180,148,188,152,accent")
            & L ("tri=194,168,188,152,192,160,accent")
            & L ("tri=92,168,91,175,87,181,base")
            & L ("tri=92,168,87,181,81,185,base")
            & L ("tri=92,168,81,185,74,186,base")
            & L ("tri=92,168,74,186,67,185,base")
            & L ("tri=92,168,67,185,61,181,base")
            & L ("tri=92,168,61,181,57,175,base")
            & L ("tri=92,168,57,175,56,168,base")
            & L ("tri=92,168,56,168,57,161,base")
            & L ("tri=92,168,57,161,61,155,base")
            & L ("tri=92,168,61,155,67,151,base")
            & L ("tri=92,168,67,151,74,150,base")
            & L ("tri=92,168,74,150,81,151,base")
            & L ("tri=92,168,81,151,87,155,base")
            & L ("tri=92,168,87,155,91,161,base"));
      elsif Icon_Id = "drawing" then
         --  A pair of compasses: its legs, the arc and the hinge.
         return Large_Page
           (Scale => 4, Glyph =>
            L ("tri=115,101,71,221,89,227,border")
            & L ("tri=115,101,89,227,133,107,border")
            & L ("tri=123,107,167,227,185,221,border")
            & L ("tri=123,107,185,221,141,101,border")
            & L ("tri=164,179,155,184,161,194,accent")
            & L ("tri=164,179,161,194,170,189,accent")
            & L ("tri=155,184,147,187,150,199,accent")
            & L ("tri=155,184,150,199,161,194,accent")
            & L ("tri=147,187,137,189,139,201,accent")
            & L ("tri=147,187,139,201,150,199,accent")
            & L ("tri=137,189,128,190,128,202,accent")
            & L ("tri=137,189,128,202,139,201,accent")
            & L ("tri=128,190,119,189,117,201,accent")
            & L ("tri=128,190,117,201,128,202,accent")
            & L ("tri=119,189,109,187,106,199,accent")
            & L ("tri=119,189,106,199,117,201,accent")
            & L ("tri=109,187,101,184,95,194,accent")
            & L ("tri=109,187,95,194,106,199,accent")
            & L ("tri=101,184,92,179,86,189,accent")
            & L ("tri=101,184,86,189,95,194,accent")
            & L ("tri=148,100,146,108,142,114,accent")
            & L ("tri=148,100,142,114,136,118,accent")
            & L ("tri=148,100,136,118,128,120,accent")
            & L ("tri=148,100,128,120,120,118,accent")
            & L ("tri=148,100,120,118,114,114,accent")
            & L ("tri=148,100,114,114,110,108,accent")
            & L ("tri=148,100,110,108,108,100,accent")
            & L ("tri=148,100,108,100,110,92,accent")
            & L ("tri=148,100,110,92,114,86,accent")
            & L ("tri=148,100,114,86,120,82,accent")
            & L ("tri=148,100,120,82,128,80,accent")
            & L ("tri=148,100,128,80,136,82,accent")
            & L ("tri=148,100,136,82,142,86,accent")
            & L ("tri=148,100,142,86,146,92,accent"));
      elsif Icon_Id = "html" then
         --  A globe: a disc, then the equator, a meridian, two parallels and
         --  an oval of two more meridians cut out of it.
         return Large_Page
           (Scale => 4, Glyph =>
            L ("tri=202,152,199,171,192,189,accent")
            & L ("tri=202,152,192,189,180,204,accent")
            & L ("tri=202,152,180,204,165,216,accent")
            & L ("tri=202,152,165,216,147,223,accent")
            & L ("tri=202,152,147,223,128,226,accent")
            & L ("tri=202,152,128,226,109,223,accent")
            & L ("tri=202,152,109,223,91,216,accent")
            & L ("tri=202,152,91,216,76,204,accent")
            & L ("tri=202,152,76,204,64,189,accent")
            & L ("tri=202,152,64,189,57,171,accent")
            & L ("tri=202,152,57,171,54,152,accent")
            & L ("tri=202,152,54,152,57,133,accent")
            & L ("tri=202,152,57,133,64,115,accent")
            & L ("tri=202,152,64,115,76,100,accent")
            & L ("tri=202,152,76,100,91,88,accent")
            & L ("tri=202,152,91,88,109,81,accent")
            & L ("tri=202,152,109,81,128,78,accent")
            & L ("tri=202,152,128,78,147,81,accent")
            & L ("tri=202,152,147,81,165,88,accent")
            & L ("tri=202,152,165,88,180,100,accent")
            & L ("tri=202,152,180,100,192,115,accent")
            & L ("tri=202,152,192,115,199,133,accent")
            & L ("tri=54,148,202,148,202,156,base")
            & L ("tri=54,148,202,156,54,156,base")
            & L ("tri=124,78,132,78,132,226,base")
            & L ("tri=124,78,132,226,124,226,base")
            & L ("tri=65,119,97,112,96,104,base")
            & L ("tri=65,119,96,104,64,111,base")
            & L ("tri=97,112,128,110,128,102,base")
            & L ("tri=97,112,128,102,96,104,base")
            & L ("tri=128,110,159,112,160,104,base")
            & L ("tri=128,110,160,104,128,102,base")
            & L ("tri=159,112,191,119,192,111,base")
            & L ("tri=159,112,192,111,160,104,base")
            & L ("tri=64,193,96,200,97,192,base")
            & L ("tri=64,193,97,192,65,185,base")
            & L ("tri=96,200,128,202,128,194,base")
            & L ("tri=96,200,128,194,97,192,base")
            & L ("tri=128,202,160,200,159,192,base")
            & L ("tri=128,202,159,192,128,194,base")
            & L ("tri=160,200,192,193,191,185,base")
            & L ("tri=160,200,191,185,159,192,base")
            & L ("tri=162,152,161,171,169,172,base")
            & L ("tri=162,152,169,172,170,152,base")
            & L ("tri=161,171,157,188,165,190,base")
            & L ("tri=161,171,165,190,169,172,base")
            & L ("tri=157,188,152,202,159,206,base")
            & L ("tri=157,188,159,206,165,190,base")
            & L ("tri=152,202,144,213,150,219,base")
            & L ("tri=152,202,150,219,159,206,base")
            & L ("tri=144,213,136,220,140,227,base")
            & L ("tri=144,213,140,227,150,219,base")
            & L ("tri=136,220,128,222,128,230,base")
            & L ("tri=136,220,128,230,140,227,base")
            & L ("tri=128,222,120,220,116,227,base")
            & L ("tri=128,222,116,227,128,230,base")
            & L ("tri=120,220,112,213,106,219,base")
            & L ("tri=120,220,106,219,116,227,base")
            & L ("tri=112,213,104,202,97,206,base")
            & L ("tri=112,213,97,206,106,219,base")
            & L ("tri=104,202,99,188,91,190,base")
            & L ("tri=104,202,91,190,97,206,base")
            & L ("tri=99,188,95,171,87,172,base")
            & L ("tri=99,188,87,172,91,190,base")
            & L ("tri=95,171,94,152,86,152,base")
            & L ("tri=95,171,86,152,87,172,base")
            & L ("tri=94,152,95,133,87,132,base")
            & L ("tri=94,152,87,132,86,152,base")
            & L ("tri=95,133,99,116,91,114,base")
            & L ("tri=95,133,91,114,87,132,base")
            & L ("tri=99,116,104,102,97,98,base")
            & L ("tri=99,116,97,98,91,114,base")
            & L ("tri=104,102,112,91,106,85,base")
            & L ("tri=104,102,106,85,97,98,base")
            & L ("tri=112,91,120,84,116,77,base")
            & L ("tri=112,91,116,77,106,85,base")
            & L ("tri=120,84,128,82,128,74,base")
            & L ("tri=120,84,128,74,116,77,base")
            & L ("tri=128,82,136,84,140,77,base")
            & L ("tri=128,82,140,77,128,74,base")
            & L ("tri=136,84,144,91,150,85,base")
            & L ("tri=136,84,150,85,140,77,base")
            & L ("tri=144,91,152,102,159,98,base")
            & L ("tri=144,91,159,98,150,85,base")
            & L ("tri=152,102,157,116,165,114,base")
            & L ("tri=152,102,165,114,159,98,base")
            & L ("tri=157,116,161,133,169,132,base")
            & L ("tri=157,116,169,132,165,114,base")
            & L ("tri=161,133,162,152,170,152,base")
            & L ("tri=161,133,170,152,169,132,base"));
      elsif Icon_Id = "css" then
         --  Four colour swatches.
         return Fine_Page
           (L ("rect=15,22,15,15,accent")
            & L ("rect=34,22,15,15,border")
            & L ("rect=15,41,15,15,border")
            & L ("rect=34,41,15,15,second"));
      elsif Icon_Id = "svg" then
         --  A disc, a square and a triangle.
         return Large_Page
           (Scale => 2, Glyph =>
            L ("tri=70,62,69,68,66,74,accent")
            & L ("tri=70,62,66,74,62,78,accent")
            & L ("tri=70,62,62,78,56,81,accent")
            & L ("tri=70,62,56,81,50,82,accent")
            & L ("tri=70,62,50,82,44,81,accent")
            & L ("tri=70,62,44,81,38,78,accent")
            & L ("tri=70,62,38,78,34,74,accent")
            & L ("tri=70,62,34,74,31,68,accent")
            & L ("tri=70,62,31,68,30,62,accent")
            & L ("tri=70,62,30,62,31,56,accent")
            & L ("tri=70,62,31,56,34,50,accent")
            & L ("tri=70,62,34,50,38,46,accent")
            & L ("tri=70,62,38,46,44,43,accent")
            & L ("tri=70,62,44,43,50,42,accent")
            & L ("tri=70,62,50,42,56,43,accent")
            & L ("tri=70,62,56,43,62,46,accent")
            & L ("tri=70,62,62,46,66,50,accent")
            & L ("tri=70,62,66,50,69,56,accent")
            & L ("tri=64,72,98,72,98,106,border")
            & L ("tri=64,72,98,106,64,106,border")
            & L ("tri=46,82,66,114,26,114,border"));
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
         if Ext in "txt" | "log" | "lock" | "tex" | "bib" | "rst"
                    | "text" | "nfo" | "info" | "latex" | "ltx" | "sty" | "cls" | "dtx" | "texi" | "texinfo"
                    | "adoc" | "asciidoc" | "textile" | "rdoc" | "org" | "po" | "pot" | "ftl" | "md5" | "sha1"
                    | "sha256" | "sha512"
         then
            return Text;
         elsif Ext in "ini" | "cfg" | "conf" | "toml" | "yaml" | "yml" | "json" | "xml"
                    | "jsonl" | "ndjson" | "json5" | "jsonc" | "hjson" | "jsonld" | "geojson" | "webmanifest"
                    | "xsd" | "xsl" | "xslt" | "wsdl" | "rng" | "rdf" | "atom" | "rss" | "kml" | "gpx" | "xmi"
                    | "resx" | "xib" | "csproj" | "vcxproj" | "nuspec" | "xliff" | "xlf" | "dtd" | "sln" | "plist"
                    | "strings" | "properties" | "service" | "timer" | "socket" | "mount" | "env" | "reg" | "inf"
                    | "hcl" | "tf" | "tfvars" | "theme" | "mo" | "gmo"
         then
            return Settings;
         elsif Ext in "html" | "htm" | "xhtml"
                    | "mht" | "mhtml"
         then
            return Web_Page;
         elsif Ext in "css" | "scss" | "sass" | "less"
                    | "styl"
         then
            return Style_Sheet;
         elsif Ext in "svg" | "svgz"
                    | "eps" | "epsf" | "epsi" | "ai"
         then
            return Vector_Image;
         elsif Ext in "vue" | "svelte" | "js" | "mjs" | "ts" | "tsx" | "jsx" | "c" | "h" | "cc" | "cpp" | "cxx"
                    | "hpp" | "cs" | "py" | "rb" | "php" | "pl" | "lua" | "rs" | "go" | "java" | "kt" | "swift" | "sql"
                    | "sh" | "bash" | "bat" | "ps1" | "gpr" | "f" | "f90" | "f95" | "f03" | "f08" | "pas" | "r"
                    | "scala" | "dart" | "asm" | "s" | "diff" | "patch" | "hs" | "jl" | "groovy" | "gradle"
                    | "cmake" | "mk" | "proto" | "graphql" | "ipynb" | "tcl"
                    | "m" | "mm" | "hh" | "hxx" | "h++" | "c++" | "inl" | "ipp" | "tcc" | "tpp" | "cu" | "cuh"
                    | "pyi" | "pyx" | "pxd" | "pyw" | "rake" | "gemspec" | "ru" | "phtml" | "pm" | "pod" | "raku"
                    | "p6" | "cjs" | "jsm" | "cts" | "coffee" | "zsh" | "fish" | "ksh" | "csh" | "cmd" | "psm1"
                    | "psd1" | "vb" | "vbs" | "vba" | "cshtml" | "fs" | "fsi" | "fsx" | "lisp" | "lsp" | "el" | "scm"
                    | "ss" | "rkt" | "clj" | "cljs" | "cljc" | "edn" | "ml" | "mli" | "mll" | "mly" | "erl" | "hrl"
                    | "ex" | "exs" | "eex" | "elm" | "purs" | "nim" | "nims" | "nimble" | "zig" | "zon" | "cr"
                    | "d" | "di" | "v" | "vh" | "sv" | "svh" | "vhdl" | "vhd" | "vala" | "vapi" | "qml" | "dts"
                    | "dtsi" | "gd" | "sol" | "cob" | "cbl" | "for" | "f77" | "ftn" | "pp" | "dpr" | "lpr" | "nasm"
                    | "inc" | "y" | "yy" | "l" | "ll" | "cl" | "ocl" | "glsl" | "vert" | "frag" | "comp" | "geom"
                    | "hlsl" | "wgsl" | "metal" | "ld" | "lds" | "m4" | "ac" | "am" | "mak" | "awk" | "sed" | "vim"
                    | "jq" | "nix" | "scad" | "gcode" | "gql" | "feature" | "wat" | "jsp" | "erb" | "ejs" | "hbs"
                    | "mustache" | "twig" | "jinja" | "j2" | "liquid" | "haml" | "pug" | "jade" | "tmpl" | "tpl"
         then
            return Code;
         elsif Ext in "ads" | "adb" | "ada" then
            return Ada_Source;
         elsif Ext in "md" | "markdown" then
            return Markdown;
         elsif Ext in "png" | "jpg" | "jpeg" | "gif" | "bmp" | "webp" | "tif" | "tiff" | "ico"
                    | "xpm" | "ppm" | "pgm" | "pbm" | "heic" | "heif" | "avif" | "jxl" | "jp2" | "tga"
                    | "xcf" | "pcx" | "exr" | "psd" | "psb" | "cr2" | "cr3" | "nef" | "nrw" | "arw" | "sr2" | "dng"
                    | "raf" | "orf" | "rw2" | "pef" | "srw"
                    | "kra" | "ora" | "wmf" | "emf" | "icns" | "cur" | "ani" | "dds" | "ktx" | "ktx2" | "hdr"
                    | "qoi" | "apng" | "jpe" | "jfif" | "dib" | "hif" | "avifs" | "pnm" | "pam" | "j2k" | "j2c"
                    | "jpf" | "jpx" | "jxr" | "wdp" | "hdp" | "jng" | "mng" | "pict" | "pct" | "sgi" | "rgb" | "rgba"
                    | "ras" | "xbm" | "xwd" | "wbmp" | "jb2" | "jbig2" | "iff" | "ilbm" | "lbm" | "fits" | "crw"
                    | "dcr" | "k25" | "kdc" | "mrw" | "x3f" | "3fr" | "fff" | "erf" | "mos" | "iiq" | "rwl"
         then
            return Image;
         elsif Ext in "zip" | "7z" | "tar" | "gz" | "tgz" | "bz2" | "tbz2" | "xz" | "txz" | "zst" | "rar"
                    | "jar" | "cab" | "lz" | "lzma" | "tzst"
                    | "lha" | "lzh" | "lz4" | "lzo" | "cpio" | "arj" | "ace" | "alz" | "zoo" | "sit" | "sitx"
                    | "hqx" | "xar" | "pak" | "asar" | "shar" | "z" | "taz" | "tb2" | "tbz" | "tlz" | "br" | "bz"
                    | "war" | "ear"
         then
            return Archive;
         elsif Ext in "deb" | "rpm" | "appimage" | "flatpak" | "snap" | "apk" | "msi"
                    | "udeb" | "flatpakref" | "flatpakrepo" | "aab" | "ipa" | "pkg" | "appx" | "appxbundle"
                    | "msix" | "msixbundle" | "msu" | "gem" | "whl" | "egg" | "nupkg" | "xpi" | "crx"
         then
            return Software_Package;
         elsif Ext in "eml" | "msg" | "mbox"
                    | "emlx" | "pst" | "ost"
         then
            return Email;
         elsif Ext in "ppt" | "pptx" | "odp"
                    | "pps" | "ppsx" | "potx" | "pptm" | "otp" | "fodp" | "sxi" | "sti"
         then
            return Presentation;
         elsif Ext in "epub" | "mobi" | "azw3" | "cbz" | "cbr" | "cb7"
                    | "chm" | "hlp" | "fb2" | "azw" | "lit" | "cbt"
         then
            return Ebook;
         elsif Ext in "ttf" | "otf" | "ttc" | "woff" | "woff2"
                    | "eot" | "pfb" | "pfa" | "afm" | "pfm" | "bdf" | "pcf"
         then
            return Font;
         elsif Ext in "stl" | "obj" | "glb" | "gltf" | "3mf" | "step" | "stp" | "blend" | "fcstd"
                    | "ply" | "dae" | "fbx" | "3ds" | "igs" | "iges" | "wrl" | "vrml" | "vrm" | "usd" | "usda"
                    | "usdc" | "usdz" | "x3d" | "mtl" | "skp"
         then
            return Model;
         elsif Ext in "gguf" | "ggml" | "imatrix" | "safetensors" | "pt" | "pth" | "ckpt" | "onnx" | "ort"
                    | "tflite" | "keras" | "mlmodel" | "llamafile"
         then
            return Ai_Model;
         elsif Ext in "mp3" | "wav" | "flac" | "ogg" | "oga" | "opus" | "m4a" | "aac" | "wma" | "mid" | "midi"
                    | "aiff" | "aif" | "aifc" | "m4b" | "m4p" | "m4r" | "mp1" | "mp2" | "mpa" | "mka" | "weba"
                    | "ape" | "wv" | "mpc" | "tta" | "tak" | "dsf" | "dff" | "ac3" | "eac3" | "amr" | "awb" | "caf"
                    | "w64" | "rf64" | "bwf" | "au" | "snd" | "spx" | "ra" | "voc" | "kar" | "xm" | "s3m"
                    | "gsm" | "adts" | "3ga" | "aa" | "aax"
                    | "aaxc" | "f4a" | "f4b" | "dtshd" | "mlp" | "thd" | "mpp" | "mp+" | "mo3" | "mtm" | "stm"
                    | "ult" | "psf" | "psflib" | "sid" | "m3u" | "m3u8" | "pls" | "xspf" | "cue" | "asx" | "wax"
                    | "wvx" | "wpl"
         then
            return Audio;
         elsif Ext in "mp4" | "mkv" | "webm" | "avi" | "mov" | "wmv" | "m4v" | "mpg" | "mpeg" | "flv"
                    | "3gp" | "vob" | "ogv" | "mts" | "m2ts" | "3g2" | "f4v" | "asf" | "m1v" | "m2v" | "m2t"
                    | "mpe" | "mxf" | "divx" | "rm" | "rmvb" | "mk3d" | "y4m" | "ivf" | "qt" | "h264"
                    | "ogm" | "3gpp" | "mjpg" | "mjpeg" | "mj2" | "m4s" | "trp" | "tp" | "tod" | "m2p" | "265"
                    | "h265" | "hevc" | "264" | "avc" | "vc1" | "obu" | "bik" | "bk2" | "smk" | "flc" | "fli" | "nsv"
                    | "dv"
         then
            return Video;
         elsif Ext = "pdf" then
            return Pdf;
         elsif Ext in "doc" | "docx" | "odt" | "rtf" | "pages"
                    | "ps" | "djvu" | "djv" | "xps" | "oxps" | "wpd" | "wps" | "wri" | "abw" | "lyx" | "dot"
                    | "docm" | "dotx" | "dotm" | "ott" | "fodt" | "odm" | "odf" | "sxw" | "stw"
         then
            return Document;
         elsif Ext in "xls" | "xlsx" | "ods" | "csv" | "tsv" | "numbers"
                    | "xlt" | "xlsm" | "xlsb" | "xltx" | "xltm" | "ots" | "fods" | "sxc" | "stc" | "gnumeric"
         then
            return Spreadsheet;
         elsif Ext in "iso" | "img" | "dmg" | "vmdk" | "vdi" | "vhdx" | "qcow2"
                    | "qcow" | "wim" | "sqsh" | "squashfs" | "ova" | "ovf" | "nrg" | "mdf" | "mds" | "cdi"
                    | "toast"
         then
            return Disk_Image;
         elsif Ext in "sqlite" | "sqlite3" | "db" | "db3" | "mdb" | "accdb" | "dbf" | "h5" | "hdf5" | "npy" | "npz"
                    | "pkl" | "pickle" | "parquet" | "arrow" | "feather"
                    | "sqlite-wal" | "sqlite-shm" | "sqlite-journal" | "vscdb" | "db-wal" | "db-shm" | "db-journal"
                    | "ldb" | "odb" | "orc" | "avro" | "mat" | "rds" | "rda" | "rdata"
         then
            return Database;
         elsif Ext in "pem" | "crt" | "cer" | "der" | "csr" | "p12" | "pfx" | "gpg" | "asc" | "sig"
                    | "pub" | "p7b" | "p7c" | "p7m" | "p7s" | "p8" | "pk8" | "crl" | "jks" | "keystore" | "ppk"
                    | "kdbx" | "kdb" | "pgp"
         then
            return Certificate;
         elsif Ext in "ics"
                    | "ical" | "ifb" | "vcs"
         then
            return Calendar;
         elsif Ext in "vcf"
                    | "vcard"
         then
            return Contact;
         elsif Ext in "srt" | "vtt" | "ass" | "ssa"
                    | "sub" | "sbv" | "ttml" | "lrc"
         then
            return Subtitles;
         elsif Ext in "so" | "dll" | "dylib" | "a" | "o" | "lib"
                    | "ko" | "pyd" | "node" | "ocx" | "drv" | "sys" | "pyc" | "pyo" | "class" | "beam" | "wasm"
                    | "spv" | "hsaco" | "ptx"
         then
            return Library;
         elsif Ext in "dwg" | "dxf"
                    | "vsd" | "vsdx" | "vsdm" | "vst" | "vstx" | "odg" | "otg" | "fodg" | "sxd" | "std" | "dia"
                    | "drawio" | "cdr" | "sketch" | "fig"
         then
            return Drawing;
         elsif Ext in "exe" | "com" | "bin" | "run"
                    | "elf" | "efi" | "scr"
         then
            return Executable;
         elsif Ext in "lnk" | "url" | "desktop"
                    | "torrent" | "icloud" | "metalink" | "meta4"
         then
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
                  when Folder | Folder_Empty   => Icon_Folder_Back_Color,
                  when Archive                 => Accent_Yellow_Color,
                  when Audio                   => Accent_Purple_Color,
                  when Pdf | Calendar | Contact => Accent_Red_Color,
                  when Spreadsheet | Database | Library => Accent_Green_Color,
                  when Executable | Ada_Source => Icon_Program_Color,
                  when Software_Package        => Accent_Yellow_Color,
                  when Presentation            => Accent_Red_Color,
                  when Model | Ai_Model | Style_Sheet => Accent_Purple_Color,
                  when Vector_Image | Certificate => Accent_Yellow_Color,
                  when Code | Email | Settings | Ebook | Font | Web_Page
                     | Video | Disk_Image | Subtitles | Drawing => Accent_Blue_Color,
                  when others                  => Selection_Color),
            --  What is drawn on a page is cut out of it in the colour behind.
            when Icon_Asset_Border =>
              (if Is_Folder then Icon_Folder_Paper_Color
               elsif Kind in Image | Link then Border_Color
               else Behind),
            when Icon_Asset_Muted  => Muted_Text_Color,
            when Icon_Asset_Second => Accent_Yellow_Color);

      --  A grid coordinate on the frame, on the nearest whole pixel: rounded
      --  down, a frame's right and bottom sides came out thicker than its
      --  left and top ones.
      function PX (G : Natural) return Natural is (X + (2 * G * Size / Asset.Grid + 1) / 2);
      function PY (G : Natural) return Natural is (Y + (2 * G * Size / Asset.Grid + 1) / 2);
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
