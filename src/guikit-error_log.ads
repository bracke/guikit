with Ada.Exceptions;

package Guikit.Error_Log is
   --  An application's own error log: a text file it appends what went wrong
   --  to, for the user -- or whoever helps them -- to read afterwards. A
   --  windowed program started from a menu has nowhere else to say it: on
   --  Windows and macOS its standard error goes nowhere.
   --
   --  The application names the folder (Hostkit.Fs.Log_Directory gives the
   --  host's place for logs), so guikit decides nothing about where. The file
   --  is Folder/Application/Application.log, made on the first Write -- a run
   --  with nothing to report leaves nothing behind. Past Limit bytes it is
   --  moved aside to Application.old.log, replacing the one before, so the
   --  log never grows without bound.
   --
   --  Nothing here raises: a log that cannot be written is no new failure.
   --  Writes from several tasks are kept whole, one after another.

   --  The size past which the log is moved aside: 1 MiB.
   Default_Limit : constant := 1_048_576;

   --  Log to Folder/Application/Application.log from now on. An empty
   --  Folder or Application turns logging off.
   --
   --  @param Folder Where the host keeps logs.
   --  @param Application The application's name: its log's folder and file.
   --  @param Limit The size, in bytes, past which the log is moved aside.
   procedure Open (Folder : String; Application : String; Limit : Positive := Default_Limit);

   --  Locate the application diagnostics log.
   --
   --  @return The log file written to; "" when logging is off.
   function Path return String;

   --  Append a line, stamped with the local date and time. Does nothing when
   --  logging is off.
   --
   --  @param Message What went wrong; it may run over several lines.
   procedure Write (Message : String);

   --  Append an exception: its name, message and traceback, after Context.
   --
   --  @param Occurrence The exception.
   --  @param Context What was being done, or what it means for the user.
   procedure Write_Exception (Occurrence : Ada.Exceptions.Exception_Occurrence; Context : String);

end Guikit.Error_Log;
