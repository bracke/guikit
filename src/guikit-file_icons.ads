with Guikit.Draw;

package Guikit.File_Icons is
   --  The icons of files and folders: a folder, a page, and a page with the
   --  sign of its kind on it (an archive's zip, a note for sound, a table for
   --  a spreadsheet). Every program that lists files draws these, so they are
   --  defined once, here: files serves them to its listing, archive and search
   --  draw them with Draw.
   --
   --  A definition is text in Guikit.Draw's icon format (Icon_Format_Name),
   --  which Guikit.Draw.Parse_Icon_Asset reads.
   --
   --  Task safety: the functions are pure. Draw appends to the caller's vectors.

   --  File categories used to choose a representative icon.
   --
   --  @enum Folder Directory with unspecified contents.
   --  @enum Folder_Empty Known empty directory.
   --  @enum Text Plain text file.
   --  @enum Image Picture made of pixels.
   --  @enum Executable Runnable program.
   --  @enum Link Symbolic link.
   --  @enum Ada_Source Ada specification or body.
   --  @enum Markdown Markdown document.
   --  @enum Archive Compressed package or archive.
   --  @enum Audio Audio recording.
   --  @enum Video Video recording.
   --  @enum Pdf PDF document.
   --  @enum Document Word processing document.
   --  @enum Spreadsheet Spreadsheet workbook.
   --  @enum Code Program source or a script.
   --  @enum Software_Package Software to install.
   --  @enum Email Saved electronic mail.
   --  @enum Presentation Slides.
   --  @enum Settings Settings or structured data.
   --  @enum Ebook Electronic book or comic book.
   --  @enum Font Font file.
   --  @enum Model Three-dimensional model.
   --  @enum Ai_Model Trained model of a neural network.
   --  @enum Web_Page Web page.
   --  @enum Style_Sheet Style sheet of a web page.
   --  @enum Vector_Image Drawing made of shapes.
   --  @enum Disk_Image Image of a disk or a disc.
   --  @enum Database Database file.
   --  @enum Certificate Key, certificate or signature.
   --  @enum Calendar Calendar.
   --  @enum Contact Contacts of an address book.
   --  @enum Subtitles Subtitles of a film.
   --  @enum Library Library or object code of programs.
   --  @enum Drawing Technical drawing.
   --  @enum Unknown Fallback for unrecognized files.
   type Icon_Kind is
     (Folder,
      Folder_Empty,
      Text,
      Image,
      Executable,
      Link,
      Ada_Source,
      Markdown,
      Archive,
      Audio,
      Video,
      Pdf,
      Document,
      Spreadsheet,
      Code,
      Software_Package,
      Email,
      Presentation,
      Settings,
      Ebook,
      Font,
      Model,
      Ai_Model,
      Web_Page,
      Style_Sheet,
      Vector_Image,
      Disk_Image,
      Database,
      Certificate,
      Calendar,
      Contact,
      Subtitles,
      Library,
      Drawing,
      Unknown);

   --  The identifier of an icon, as a definition names it ("folder", "pdf").
   --
   --  @param Kind The icon.
   --  @return Its identifier.
   function Id (Kind : Icon_Kind) return String;

   --  The definition of the icon named Icon_Id.
   --
   --  @param Icon_Id An icon's identifier (see Id).
   --  @param High_Contrast Whether a page's folded corner is drawn in the
   --    border colour, as a high-contrast theme wants, and not muted.
   --  @param Producer What stands before the format's name in the first line
   --    ("files-" gives "files-icon-v1"), or "" for the name alone.
   --  @return The definition, or "" when Icon_Id names none of these icons.
   function Definition
     (Icon_Id       : String;
      High_Contrast : Boolean := False;
      Producer      : String := "")
      return String;

   --  The icon of a file by its name: by what follows the last dot, whatever
   --  its case. A name that says nothing gives Unknown.
   --
   --  @param Name The file's name, with or without a path before it.
   --  @param Is_Directory Whether it names a folder, which gives Folder.
   --  @return The icon to draw it with.
   function Kind_Of_Name
     (Name         : String;
      Is_Directory : Boolean := False)
      return Icon_Kind;

   --  Draw an icon Size pixels square from (X, Y): a folder in the folder
   --  colour, a page in the document colour with its sign in the colour of
   --  its kind (archives yellow, sound purple, film and PDFs red,
   --  spreadsheets green, the rest the accent blue). Lines on a page are cut
   --  out of it in Behind. A shape that would leave the clip is not drawn.
   --
   --  @param Rectangles Receives the icon's rectangles.
   --  @param Triangles Receives its triangles.
   --  @param Clip_Width Width of the frame.
   --  @param Clip_Height Height of the frame.
   --  @param Kind The icon.
   --  @param X Left edge.
   --  @param Y Top edge.
   --  @param Size Side of the square the icon is drawn in.
   --  @param Behind The colour the icon is drawn on.
   procedure Draw
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles   : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Kind        : Icon_Kind;
      X           : Natural;
      Y           : Natural;
      Size        : Natural;
      Behind      : Guikit.Draw.Render_Color := Guikit.Draw.Pane_Color);

end Guikit.File_Icons;
