// A pulse shorter than the one-delay path is rejected inertially (LRM 30.7).
module Buffer(input wire a, output wire y);
  assign y = a;
  specify
    (a => y) = 4;
  endspecify
endmodule

module Top;
  logic a;
  wire y;
  int trace_count = 0;
  Buffer dut(.a(a), .y(y));

  always @(y) begin
    $display("TRACE time=%0t y=%b", $time, y);
    if (y !== 1'b0) $fatal(1, "short pulse escaped at %0t", $time);
    trace_count++;
  end

  initial begin
    a = 1'b0;
    #5 a = 1'b1;
    #2 a = 1'b0;
    #10;
    if (y !== 1'b0 || trace_count != 1)
      $fatal(1, "pulse was not rejected, y=%b traces=%0d", y, trace_count);
    $display("All checks passed");
  end
endmodule
