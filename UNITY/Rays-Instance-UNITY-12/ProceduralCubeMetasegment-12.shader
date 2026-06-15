// Upgrade NOTE: upgraded instancing buffer 'MetaballProps' to new syntax.

Shader "Custom/ProceduralCubeMetasegment-12"
{
    Properties
    {
        [Header(Metasegment Settings)]
        _Color ("Metasegment Color", Color) = (1, 0.6, 0, 1)
        _LineRadius ("Segment Radius Ratio", Range(0.01, 0.45)) = 0.15

        [Header(Wireframe Settings)]
        _WireColor ("Wireframe Color", Color) = (1, 1, 1, 1)
        _WireThickness ("Wireframe Thickness", Range(0.001, 0.1)) = 0.02
    }
   
    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" }
        LOD 100

        CGINCLUDE
        #include "UnityCG.cginc"

        UNITY_INSTANCING_BUFFER_START(MetaballProps)
            UNITY_DEFINE_INSTANCED_PROP(float4, _Color)
            UNITY_DEFINE_INSTANCED_PROP(float, _LineRadius)
            UNITY_DEFINE_INSTANCED_PROP(float4, _WireColor)
            UNITY_DEFINE_INSTANCED_PROP(float, _WireThickness)
        UNITY_INSTANCING_BUFFER_END(MetaballProps)
        ENDCG

        // ==========================================
        // PASS 1: RAYMARCHED METASEGMENT CAPSULE
        // ==========================================
        Pass
        {
            Blend SrcAlpha OneMinusSrcAlpha
            Cull Off 
            ZWrite On
            
            CGPROGRAM
            #pragma target 4.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_instancing

            struct appdata
            {
                float4 vertex : POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 vertex   : SV_POSITION;
                float3 localPos : TEXCOORD0; 
                float3 worldPos : TEXCOORD1;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            float sdCapsule(float3 p, float3 a, float3 b, float r)
            {
                float3 pa = p - a, ba = b - a;
                float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
                return length(pa - ba * h) - r;
            }

            // Maps local bounds with proportional padding relative to width scaling
            float map(float3 p, float radius)
            {
                // Lock endpoints strictly inside the local bounding extents (-0.5 to 0.5)
                // Leaving a small 0.05 margin so the caps are beautifully rounded before hitting the box face
                float3 pA = float3(-0.45, 0.0, 0.0);
                float3 pB = float3( 0.45, 0.0, 0.0);

                return sdCapsule(p, pA, pB, radius);
            }

            float3 getNormal(float3 p, float radius)
            {
                float2 e = float2(0.001, 0.0);
                return normalize(float3(
                    map(p + e.xyy, radius) - map(p - e.xyy, radius),
                    map(p + e.yxy, radius) - map(p - e.yxy, radius),
                    map(p + e.yyx, radius) - map(p - e.yyx, radius)
                ));
            }

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);
                
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.localPos = v.vertex.xyz;
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);

                // Reconstruct a clean, un-skewed world ray direction first
                float3 worldRayDir = normalize(i.worldPos - _WorldSpaceCameraPos);
                
                // Transform the pristine world ray direction back into local space
                float3 rayDir = normalize(mul((float3x3)unity_WorldToObject, worldRayDir));
                float3 rayOrigin = i.localPos;

                // Extract the uniform scale components from the transformation matrix
                // to fix non-uniform tracking step clamping
                float scaleX = length(float3(unity_ObjectToWorld[0].x, unity_ObjectToWorld[1].x, unity_ObjectToWorld[2].x));
                float scaleY = length(float3(unity_ObjectToWorld[0].y, unity_ObjectToWorld[1].y, unity_ObjectToWorld[2].y));
                
                // Dynamic radius adjustment: scales radius down proportionally if the object is stretched long
                // to keep the visual width consistent, preventing the capsule from turning into a thick "clumsy log"
                float configRadius = UNITY_ACCESS_INSTANCED_PROP(MetaballProps, _LineRadius);
                float adjustedRadius = configRadius * (scaleY / scaleX);

                float t = 0.0;
                float maxDistance = 5.0;
                bool hit = false;
                float3 p = rayOrigin;

                for (int step = 0; step < 80; step++)
                {
                    p = rayOrigin + rayDir * t;
                    
                    // Strict local bounding box check
                    if (any(abs(p) > 0.501)) {
                        break;
                    }

                    float d = map(p, adjustedRadius);
                    if (d < 0.0005) 
                    {
                        hit = true;
                        break;
                    }
                    
                    // Multiply step by a safely calculated minimum scale multiplier
                    // to prevent marching skipping artifacts through long boundaries
                    t += d * 0.95;
                    if (t > maxDistance) break;
                }

                if (hit)
                {
                    float3 normal = getNormal(p, adjustedRadius);
                    
                    // Lighting calculation in local space
                    float3 localLightDir = normalize(mul((float3x3)unity_WorldToObject, float3(0.5, 1.0, -0.4)));
                    float diffuse = max(0.2, dot(normal, localLightDir));
                    
                    float4 baseColor = UNITY_ACCESS_INSTANCED_PROP(MetaballProps, _Color);
                    return float4(baseColor.rgb * diffuse, baseColor.a);
                }

                discard;
                return 0;
            }
            ENDCG
        }

        // ==========================================
        // PASS 2: PROCEDURAL TRIANGLE WIREFRAME GRID
        // ==========================================
        Pass
        {
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            Cull Off
            ZTest Always 

            CGPROGRAM
            #pragma target 4.0 
            #pragma vertex vert
            #pragma geometry geom
            #pragma fragment frag
            #pragma multi_compile_instancing

            struct appdata
            {
                float4 vertex : POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2g
            {
                float4 vertex : SV_POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct g2f
            {
                float4 vertex : SV_POSITION;
                float3 barycentric : TEXCOORD0; 
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            v2g vert(appdata v)
            {
                v2g o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);
                o.vertex = UnityObjectToClipPos(v.vertex);
                return o;
            }

            [maxvertexcount(3)]
            void geom(triangle v2g input[3], inout TriangleStream<g2f> triStream)
            {
                g2f o;
                UNITY_SETUP_INSTANCE_ID(input[0]);

                for (int idx = 0; idx < 3; idx++)
                {
                    UNITY_TRANSFER_INSTANCE_ID(input[idx], o);
                    o.vertex = input[idx].vertex;
                    
                    if (idx == 0) o.barycentric = float3(1, 0, 0);
                    if (idx == 1) o.barycentric = float3(0, 1, 0);
                    if (idx == 2) o.barycentric = float3(0, 0, 1);
                    
                    triStream.Append(o);
                }
            }

            fixed4 frag(g2f i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);
                float minBary = min(min(i.barycentric.x, i.barycentric.y), i.barycentric.z);
                
                float configThickness = UNITY_ACCESS_INSTANCED_PROP(MetaballProps, _WireThickness);
                float wireAlpha = step(minBary, configThickness);
                if (wireAlpha < 0.001) discard;

                float4 targetWireColor = UNITY_ACCESS_INSTANCED_PROP(MetaballProps, _WireColor);
                return float4(targetWireColor.rgb, targetWireColor.a * wireAlpha);
            }
            ENDCG
        }
    }
}