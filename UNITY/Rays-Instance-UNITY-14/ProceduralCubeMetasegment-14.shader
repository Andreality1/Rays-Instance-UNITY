// Upgrade NOTE: upgraded instancing buffer 'MetaballProps' to new syntax.

Shader "Custom/ProceduralCubeMetasegment-14"
{
    Properties
    {
        [Header(Metasegment Settings)]
        _Color ("Metasegment Color", Color) = (1, 0.6, 0, 1)
        _LineRadius ("Cylinder Radius", Range(0.01, 0.5)) = 0.15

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
        // PASS 1: FIXED ISOTROPIC CYLINDER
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

            // Evaluates exact distance to a horizontal cylinder
            float sdCylinderX(float3 p, float halfLength, float r)
            {
                float radialDist = length(p.yz) - r;
                float axialDist = abs(p.x) - halfLength;
                
                float externalDist = length(max(float2(axialDist, radialDist), 0.0));
                float internalDist = min(max(axialDist, radialDist), 0.0);
                
                return externalDist + internalDist;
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

                // 1. Recover the precise scale from the transformation matrix rows
                float scaleX = length(float3(unity_ObjectToWorld[0].x, unity_ObjectToWorld[1].x, unity_ObjectToWorld[2].x));
                float scaleY = length(float3(unity_ObjectToWorld[0].y, unity_ObjectToWorld[1].y, unity_ObjectToWorld[2].y));
                float scaleZ = length(float3(unity_ObjectToWorld[0].z, unity_ObjectToWorld[1].z, unity_ObjectToWorld[2].z));
                float3 objectScale = float3(scaleX, scaleY, scaleZ);

                // 2. Generate a clean, un-skewed world ray direction
                float3 worldRayDir = normalize(i.worldPos - _WorldSpaceCameraPos);
                
                // 3. Bring ray direction to local space, but multiply by scale to make tracking isotropic
                float3 rayDir = normalize(mul((float3x3)unity_WorldToObject, worldRayDir));
                
                // Scale origin and ray direction into true proportional un-stretched local units
                float3 rayOrigin = i.localPos * objectScale;
                rayDir = normalize(rayDir * objectScale);

                float rawRadius = UNITY_ACCESS_INSTANCED_PROP(MetaballProps, _LineRadius);
                
                // The box half-extents in true un-scaled world tracking dimensions
                float3 halfBounds = 0.5 * objectScale;

                float t = 0.0;
                float maxDistance = 20.0; 
                bool hit = false;
                float3 p = rayOrigin;

                // Precision Raymarching Loop
                for (int step = 0; step < 120; step++)
                {
                    p = rayOrigin + rayDir * t;
                    
                    // Check bounding volume in true proportional space
                    if (any(abs(p) > halfBounds + 0.01)) {
                        break;
                    }

                    // Map cylinder using actual un-stretched lengths
                    float d = sdCylinderX(p, halfBounds.x, rawRadius);
                    
                    if (d < 0.0005) 
                    {
                        hit = true;
                        break;
                    }
                    
                    t += d * 0.95;
                    if (t > maxDistance) break;
                }

                if (hit)
                {
                    // Compute normals directly in the corrected space
                    float2 e = float2(0.001, 0.0);
                    float3 normal = normalize(float3(
                        sdCylinderX(p + e.xyy, halfBounds.x, rawRadius) - sdCylinderX(p - e.xyy, halfBounds.x, rawRadius),
                        sdCylinderX(p + e.yxy, halfBounds.x, rawRadius) - sdCylinderX(p - e.yxy, halfBounds.x, rawRadius),
                        sdCylinderX(p + e.yyx, halfBounds.x, rawRadius) - sdCylinderX(p - e.yyx, halfBounds.x, rawRadius)
                    ));
                    
                    // Standard lighting in object tracking coordinates
                    float3 worldLightDir = normalize(float3(0.5, 1.0, -0.4));
                    float3 localLightDir = normalize(mul((float3x3)unity_WorldToObject, worldLightDir) * objectScale);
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